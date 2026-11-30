# Installing the RTL9086C (Weifu / SmartChip S9012P) WiFi driver

This guide covers a **fresh install from scratch** on a Tanix W2 (Amlogic
S905W2) running Armbian / Debian, kernel `6.18.59-meson64` (aarch64).

The RTL9086C is an 11n 2.4 GHz 1T1R SDIO chip (SDIO ID `02e7:9086`) that is
not supported by the mainline `rtw88` driver. This repository adds support for
it on top of `lwfinger/rtw88`.

> **Read this first:** three things are required and are **not** all in this
> repository, because they are board- or vendor-specific:
> 1. **Firmware** `rtw9086c_fw.bin` — proprietary, NOT in the repo (see
>    `firmware/README.md`). Without it the chip will not boot.
> 2. **Board power (PWM)** — the chip is powered through a PWM channel; this
>    must be enabled before the driver loads (handled by `install-tanix.sh`).
> 3. **Matching kernel** — the modules must be built against the exact kernel
>    you are running.

---

## 1. Prerequisites

    sudo apt update
    sudo apt install -y build-essential git bc \
        linux-headers-$(uname -r)

Make sure the kernel headers for your running kernel are installed:

    ls /lib/modules/$(uname -r)/build

If that directory does not exist, install the matching `linux-headers-*`
package first.

## 2. Get the firmware

The firmware is **not** distributed here (proprietary vendor blob). It can be
**built automatically** from a vendor firmware image with `extract_fw.sh`,
which reads the length/offset from the image header, extracts the firmware,
verifies the md5, and installs it:

    # 1. get the vendor image (public driver package), e.g.:
    #    https://github.com/ChalesYu/rtl8822bs-aml
    #    -> trunk_driver/fw/ram-fw-908x-old-r1549.bin

    # 2. build + install the firmware (reads header, verifies md5):
    sudo ./firmware/extract_fw.sh /path/to/ram-fw-908x-old-r1549.bin

    # verify (must match):
    md5sum /lib/firmware/rtw88/rtw9086c_fw.bin
    # 19d7d98566fd1bf928d0a68c82e4a031

If you already have `rtw9086c_fw.bin` (e.g. copied from a working device),
just place it at `/lib/firmware/rtw88/rtw9086c_fw.bin`.

See `firmware/README.md` for details.

## 3. Build the modules

    make clean
    make ARCH=arm64 KERNELDIR=/lib/modules/$(uname -r)/build -j4

This produces `rtw_core.ko`, `rtw_8723x.ko`, `rtw_sdio.ko`, `rtw_9086c.ko`,
`rtw_9086cs.ko` (plus modules for other chips). A clean build has **0 errors
and 0 warnings**.

## 4. Power the chip and load the driver

The board-specific power-up (PWM) and the correct module load order are
automated by `install-tanix.sh`:

    sudo ./install-tanix.sh

This will:
- enable PWM on `pwmchip0/pwm0` (period 30541, duty 15270) to power the chip,
- `modprobe mac80211` (not autoloaded on a fresh system),
- `insmod` the modules in order: `rtw_core`, `rtw_8723x`, `rtw_sdio`,
  `rtw_9086c`, `rtw_9086cs`,
- wait for `wlan0` to appear.

If you prefer to do it by hand:

    # power (PWM)
    echo 0 > /sys/class/pwm/pwmchip0/export
    echo 30541 > /sys/class/pwm/pwmchip0/pwm0/period
    echo 15270 > /sys/class/pwm/pwmchip0/pwm0/duty_cycle
    echo 1     > /sys/class/pwm/pwmchip0/pwm0/enable

    # load
    modprobe mac80211
    insmod rtw_core.ko
    insmod rtw_8723x.ko
    insmod rtw_sdio.ko
    insmod rtw_9086c.ko
    insmod rtw_9086cs.ko

## 5. Verify

    ip link show wlan0
    dmesg | tail -40

A successful bring-up shows the firmware download completing and `wlan0`
appearing with a permanent MAC address. Then connect:

    nmcli device wifi list
    nmcli device wifi connect "<SSID>" password "<PSK>"

---

## Notes and limitations

- **One load per cold boot.** Load the modules once after boot; do not
  `rmmod`/`insmod` repeatedly in the same session.
- **Kernel version matters.** If you change the kernel, rebuild the modules
  (step 3). Pre-built `.ko` files will not load on a different kernel
  (`version magic` mismatch).
- **GPIO54** is the chip reset line (active-low) and is driven automatically
  by the driver/SDIO stack — do not toggle it manually.
- **Firmware is not redistributed** for licensing reasons (see `NOTICE`).

## Troubleshooting

| Symptom | Likely cause |
|---|---|
| `wlan0` never appears | firmware missing, or PWM not applied |
| `insmod: Unknown symbol` | `mac80211` not loaded, or wrong load order |
| `insmod: version magic ... mismatch` | modules built for a different kernel |
| `dmesg`: firmware download fails | wrong/missing `rtw9086c_fw.bin` |
| No scan results | chip powered but firmware did not boot — check PWM + firmware md5 |
