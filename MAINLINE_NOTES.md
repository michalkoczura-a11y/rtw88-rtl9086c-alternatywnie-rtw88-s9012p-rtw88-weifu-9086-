# RTL9086C (Weifu / SmartChip S9012P) — mainline readiness notes

This document is aimed at `linux-wireless` reviewers. It records which parts
of the RTL9086C support are **vendor-derived quirks** (reverse-engineered from
the Realtek/Weifu vendor driver), why they exist, and what would need to change
before this could be proposed for `wireless-next`. It is *not* user
documentation — see `README.md` and `INSTALL.md` for that.

The driver currently works end-to-end on the reference device
(Tanix W2 / S905W2): scan → associate → data → ping. The goal of this note is
to be honest about the technical debt, not to claim upstream readiness.

## 1. What this chip is

- SDIO device `02e7:9086`, 802.11n 2.4 GHz 1T1R.
- The MAC/PHY is driven by an on-chip **MCU** running proprietary firmware
  (`rtw9086c_fw.bin`, not redistributable). The host does **not** program the
  radio directly; it talks to the MCU over a mailbox.
- This is fundamentally different from the PCIe/USB rtw88 chips, where the
  host driver owns the MAC/PHY registers. It is closer in spirit to the
  SDIO+MCU designs (e.g. rtw88's own 8703b/8723d still program registers
  directly; the 9086 does not).

## 2. Vendor-derived quirks (the technical debt)

Each item below is a deliberate, documented deviation. They are grouped by
how hard they would be to upstream.

### 2.1 Mailbox / UMSG command bridge  (hard to upstream as-is)

`rtw9086c_mcu_cmd()` in `rtw9086c.c` implements a register-level mailbox:

```
write32(0x300)=cmd, write32(0x304)=send_len, write32(0x308)=recv_len
args:      write32(0x30C + 4*i) = send[i]
handshake: write32(0x3E8)=0x12345678, write8(0x3F0)=1
ack:       poll read32(0x3E8) until 0x000000aa
response:  recv_len words read back from 0x304 + 4*i
```

This is **not** the standard rtw88 H2C/C2H path. Upstreaming it cleanly would
mean either (a) expressing these as proper H2C commands through the existing
`rtw_fw_send_h2c_command()` machinery, or (b) introducing a small, documented
"MCU mailbox" abstraction in the core that other MCU-based chips could share.
Neither is a small change.

### 2.2 Vendor power-on + firmware download  (hard to upstream as-is)

`rtw9086c_fw_download()` (~100 lines) hard-codes the vendor RICHV100 power-on
and download sequence:

```
hw_mcu_disable (0xe4=0, 0x94=0)
hw_mcu_enable  (0x94=0x6, 0xe4=0x1)
write fw image 4 bytes at a time into FIFO 0xE8
hw_mcu_startup (0xe4=0x2, 0x94=0x7)
poll mailbox 0x3e8 for 0xaa, then DW_FW
```

The FIFO at 0xE8 **requires CMD53 4-byte block writes**; byte-wise CMD52 does
not push words into the FIFO. This is why `rtw_sdio_use_memcpy_io()` returns
true for `(addr & 0xFFFF) == 0x00E8` on this chip.

Upstreaming would require moving this into the firmware-API layer
(`fw.c`) as a chip op, with the power-on sequence expressed as a proper
`->power_on` callback rather than inlined in the download routine.

### 2.3 HCT bypass during bulk FIFO writes  (medium)

The RTL9086C needs the HCT (hardware control) block resumed around any
register access below 0x100 in MAC space. This is now encapsulated in
`rtw_sdio_hct_enter()` / `rtw_sdio_hct_leave()` in `sdio.c` (previously
open-coded in all six accessors).

During firmware download the driver must keep the data path enabled and skip
the per-access HCT dance for the 0xE8 FIFO writes. This is done with a
`bool hct_bypass` flag in `struct rtw_dev` (`main.h`), set around the download
loop. A cleaner design would scope the bypass to the SDIO layer (e.g. a
per-transfer flag) rather than a field on the global `rtw_dev`.

### 2.4 Scan / channel / join via MCU  (medium)

Because the MCU owns the radio, the host cannot retune by writing PHY
registers. Instead:

- **Scan**: `rtw9086c_scan_notify()` sends `HW_SET_MLME_SITE` (0x5b) rather
  than the standard `H2C_CMD_SCAN` (0x59).
- **Channel**: `rtw9086c_set_channel()` sends `CHNLBW_MODE` (0x48) to the MCU.
- **Join / media status**: `rtw9086c_media_status()` / `rtw9086c_mlme_join()`
  send the corresponding UMSG ops.

These are all "tell the MCU what to do" rather than "program the hardware".
Upstreaming means mapping them onto the existing cfg80211/mac80211 hooks in a
way reviewers accept — likely as chip ops that the core calls, with the
mailbox transport abstracted (see 2.1).

## 3. Known functional gaps

- **One load per cold boot**: repeated `rmmod`/`insmod` in the same session can
  hang the SDIO path. Not investigated to root cause yet.

The `query_phy_status()` signal reporting gap is now fixed: the 9086C does not
use the page0/page1 scheme, and the first `phy_status` byte is the path-A AGC
word, not a page selector. The accessors now follow the vendor
`recv_phy_status_st` byte layout and derive the signal the same way the vendor
driver does (CCK LNA/VGA table, OFDM `((pwdb >> 1) & 0x7f) - 110`). `iw link`
reports a stable value (e.g. -46 dBm) instead of 0 dBm.

## 4. What is already clean

- No raw `printk`/`pr_*`; all logging goes through `rtw_warn0/`rtw_dbg`.
- `rtw9086c_hw_spec` is complete and exported.
- HCT handling is factored into helpers (no open-coded chip checks in the
  accessors).
- Vendor-RE provenance is documented in comments with a consistent
  `RTL9086C <area>:` tag.
- Builds with 0 errors / 0 warnings; `checkpatch` clean on the recent diffs.
- Power-on / FW-download register accesses use named `REG_9086_*` macros
  instead of inline magic numbers.

## 5. Suggested path to upstream (if pursued)

The chip already plugs into the standard `rtw_chip_ops` framework: power_on,
fw_download, scan_notify, set_channel, query_phy_status, mlme_join and
macid_cfg are all wired as chip ops, and the driver reuses the shared
rtw8723x 11n base. The remaining work is about the *content* of those ops,
not the structure:

1. Abstract the mailbox transport (2.1) into a small core helper. The whole
   UMSG bridge is already funnelled through a single `rtw9086c_mcu_cmd()`
   (19 call sites), so this is a localized change: add a generic
   `send_cmd`-style chip op and route the mailbox through it.
2. Move power-on + FW download (2.2) into `fw.c` as chip ops. The RICHV100
   sequence is already a `fw_download` op; the work is to express it through
   the generic firmware-download helpers rather than raw register writes.
3. Scope the HCT bypass (2.3) to the SDIO layer.
4. Map scan/channel/join (2.4) onto existing cfg80211 hooks as chip ops.
5. `query_phy_status` (3) is done.
6. Split into a reviewable patch series with `Signed-off-by`, and post to
   `linux-wireless` for early feedback.

Until then, this is best consumed as an out-of-tree / DKMS module.
