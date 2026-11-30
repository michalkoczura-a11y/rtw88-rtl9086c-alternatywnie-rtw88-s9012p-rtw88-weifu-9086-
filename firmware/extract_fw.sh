#!/bin/sh
# Extract the RTL9086C firmware from a device that already has it.
# The firmware is proprietary and is NOT distributed with this driver.
#
# Usage: sudo ./extract_fw.sh [output_path]
set -e

SRC=/lib/firmware/rtw88/rtw9086c_fw.bin
DST="${1:-./rtw9086c_fw.bin}"

if [ ! -f "$SRC" ]; then
    echo "ERROR: $SRC not found on this device." >&2
    echo "This device does not have the RTL9086C firmware installed." >&2
    echo "Obtain it from the vendor driver package instead." >&2
    exit 1
fi

cp "$SRC" "$DST"
echo "Copied $SRC -> $DST"
echo -n "md5: "; md5sum "$DST" | awk '{print $1}'
echo "expected: 19d7d98566fd1bf928d0a68c82e4a031"
