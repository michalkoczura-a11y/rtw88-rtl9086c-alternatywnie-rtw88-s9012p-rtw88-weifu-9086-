# RTL9086C firmware

The RTL9086C (Weifu / SmartChip S9012P) needs a proprietary firmware image:

    rtw9086c_fw.bin   (132328 bytes, md5 19d7d98566fd1bf928d0a68c82e4a031)

This file is **NOT** included in this repository because it is proprietary
vendor firmware (owned by Realtek / Weifu / SmartChip) and is not covered by
the GPL-2.0 / BSD-3-Clause license of the driver source. Redistributing it
would be a license violation.

## How to obtain it

### Option A — extract from a device that already has it
If your device (e.g. a Tanix W2 / S905W2 TV box) already runs a vendor driver
with working WiFi, the firmware is present on the device. Copy it out:

    # on the device, as root:
    cp /lib/firmware/rtw88/rtw9086c_fw.bin ./rtw9086c_fw.bin

or use the helper script in this directory:

    sudo ./extract_fw.sh

### Option B — from the vendor driver package
The firmware ships inside the vendor's official driver package for the
S9012P / RTL9086X chip. Extract `rtw9086c_fw.bin` from it and place it at:

    /lib/firmware/rtw88/rtw9086c_fw.bin

## Install

    sudo mkdir -p /lib/firmware/rtw88
    sudo cp rtw9086c_fw.bin /lib/firmware/rtw88/

or, if the file is already in this directory:

    sudo make install_fw

## Verify

    md5sum /lib/firmware/rtw88/rtw9086c_fw.bin
    # expected: 19d7d98566fd1bf928d0a68c82e4a031
