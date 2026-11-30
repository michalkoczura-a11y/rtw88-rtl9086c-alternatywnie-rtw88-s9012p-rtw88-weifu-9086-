# RTL9086C firmware

The RTL9086C (Weifu / SmartChip S9012P) needs a proprietary firmware image:

    rtw9086c_fw.bin   (132328 bytes, md5 19d7d98566fd1bf928d0a68c82e4a031)

This file is **NOT** included in this repository because it is proprietary
vendor firmware (owned by Realtek / Weifu / SmartChip) and is not covered by
the GPL-2.0 / BSD-3-Clause license of the driver source. Redistributing it
would be a license violation.

However, the firmware can be **reproduced deterministically** from a vendor
firmware image that ships inside the Realtek/Amlogic driver package. The
`extract_fw.sh` helper in this directory does exactly that.

## How to obtain it

### Option A — build it from a vendor firmware image (recommended)

The vendor driver package `rtl8822bs-aml` contains a firmware container:

    ram-fw-908x-old-r1549.bin   (132348 bytes)

This is a 20-byte header followed by the firmware image. The header
(little-endian u32 words) is:

| offset | field        | value (for this file) |
|--------|--------------|-----------------------|
| 0      | magic        | `0x9083affa` (magic `0xaffa` + interface `0x9083`) |
| 4      | rom_type / fw_num | `0x00000100` |
| 8      | reserved     | `0` |
| 12     | **fw0_length** | **132328** (length of the firmware image) |
| 16     | **fw0_offset** | **20** (where the firmware image starts) |

The firmware that rtw88 uploads to the chip is exactly `fw0`: the bytes
`[fw0_offset, fw0_offset + fw0_length)`. The 20-byte container header is
**not** sent to the chip, so it is stripped. For `ram-fw-908x-old-r1549.bin`
this yields the 132328-byte `rtw9086c_fw.bin` with md5
`19d7d98566fd1bf928d0a68c82e4a031`.

Get the vendor image from the public driver package, e.g.:

    https://github.com/ChalesYu/rtl8822bs-aml
    -> trunk_driver/fw/ram-fw-908x-old-r1549.bin

Then run the helper (it reads the length/offset from the header, extracts
`fw0`, verifies the md5, and installs it):

    sudo ./extract_fw.sh /path/to/ram-fw-908x-old-r1549.bin

If you run it with no argument, it looks for the vendor image in a few common
locations and prints instructions if it cannot find one.

### Option B — copy from a device that already has it

If your device (e.g. a Tanix W2 / S905W2 TV box) already runs a vendor driver
with working WiFi, the firmware is present on the device. Copy it out:

    # on the device, as root:
    cp /lib/firmware/rtw88/rtw9086c_fw.bin ./rtw9086c_fw.bin

## Install

`extract_fw.sh` installs the file to `/lib/firmware/rtw88/rtw9086c_fw.bin`
automatically. To install a file you already have:

    sudo mkdir -p /lib/firmware/rtw88
    sudo cp rtw9086c_fw.bin /lib/firmware/rtw88/

or, if the file is already in this directory:

    sudo make install_fw

## Verify

    md5sum /lib/firmware/rtw88/rtw9086c_fw.bin
    # expected: 19d7d98566fd1bf928d0a68c82e4a031
