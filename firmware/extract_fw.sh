#!/bin/sh
# extract_fw.sh - build rtw9086c_fw.bin from a vendor firmware image.
#
# The RTL9086C (Weifu / SmartChip S9012P) firmware is a proprietary vendor
# blob and is NOT distributed with this driver. However, it can be reproduced
# deterministically from a vendor firmware image that ships inside the
# Realtek/Amlogic driver package (e.g. rtl8822bs-aml):
#
#     ram-fw-908x-old-r1549.bin   (132348 bytes)
#
# That file is a small container: a 20-byte header followed by one or more
# firmware images. The header (little-endian u32 words) is:
#
#     off 0 : magic 0x9083affa  (magic 0xaffa + interface 0x9083)
#     off 4 : rom_type / firmware_num
#     off 8 : reserved
#     off 12: fw0_length   <- length of the first firmware image
#     off 16: fw0_offset   <- offset where the first firmware image starts
#
# The firmware that rtw88 uploads to the chip is exactly fw0: the bytes
# [fw0_offset, fw0_offset + fw0_length). The 20-byte container header is NOT
# sent to the chip, so it is stripped. For ram-fw-908x-old-r1549.bin this
# yields a 132328-byte file with md5 19d7d98566fd1bf928d0a68c82e4a031.
#
# This script reads the length/offset from the header (it does NOT hardcode
# them), extracts fw0, verifies the md5, and installs it to
# /lib/firmware/rtw88/rtw9086c_fw.bin.
#
# Usage:
#   sudo ./extract_fw.sh <vendor-fw-image> [output_path]
#
#   <vendor-fw-image>  path to ram-fw-908x*.bin (or any image with the same
#                      container header). Obtain it from the vendor driver
#                      package, e.g. the public repo:
#                        https://github.com/ChalesYu/rtl8822bs-aml
#                        trunk_driver/fw/ram-fw-908x-old-r1549.bin
#   [output_path]      where to write rtw9086c_fw.bin
#                      (default: /lib/firmware/rtw88/rtw9086c_fw.bin)
#
# If no argument is given, the script looks for a vendor image in a few
# common locations and, failing that, prints instructions.

set -e

EXPECT_MD5=19d7d98566fd1bf928d0a68c82e4a031
DEFAULT_OUT=/lib/firmware/rtw88/rtw9086c_fw.bin

die() { echo "ERROR: $*" >&2; exit 1; }

# --- locate the vendor image ----------------------------------------------
SRC="$1"
if [ -z "$SRC" ]; then
    for cand in \
        ./ram-fw-908x-old-r1549.bin \
        ./firmware/ram-fw-908x-old-r1549.bin \
        /root/rtl8822bs-aml/trunk_driver/fw/ram-fw-908x-old-r1549.bin \
        /lib/firmware/ram-fw-908x-old-r1549.bin
    do
        if [ -f "$cand" ]; then SRC="$cand"; break; fi
    done
fi

if [ -z "$SRC" ] || [ ! -f "$SRC" ]; then
    cat >&2 <<EOF
ERROR: vendor firmware image not found.

This script needs the vendor firmware container, e.g.:
    ram-fw-908x-old-r1549.bin   (132348 bytes)

Download it from the vendor driver package, for example:
    https://github.com/ChalesYu/rtl8822bs-aml
    -> trunk_driver/fw/ram-fw-908x-old-r1549.bin

Then run:
    sudo $0 /path/to/ram-fw-908x-old-r1549.bin
EOF
    exit 1
fi

OUT="${2:-$DEFAULT_OUT}"

echo "==> Source image : $SRC ($(wc -c < "$SRC" | tr -d ' ') bytes)"

# --- read the container header (20 bytes, little-endian u32) --------------
# We read the 5 u32 words with od and parse them in shell.
HDR=$(od -An -tu4 -N20 "$SRC")
set -- $HDR
MAGIC=$1
FW0_LEN=$4
FW0_OFF=$5

echo "    header: magic=$MAGIC fw0_length=$FW0_LEN fw0_offset=$FW0_OFF"

# sanity checks
[ -n "$FW0_LEN" ] && [ -n "$FW0_OFF" ] || die "could not parse header (unexpected format)"
# magic low 16 bits should be 0xaffa (0x9083affa as u32)
if [ "$MAGIC" != "2424549370" ]; then
    echo "WARNING: unexpected magic ($MAGIC, expected 2424549370 = 0x9083affa)." >&2
    echo "         Continuing anyway, but this may not be a 908x firmware image." >&2
fi
[ "$FW0_LEN" -gt 0 ] 2>/dev/null || die "fw0_length is zero or invalid ($FW0_LEN)"
[ "$FW0_OFF" -ge 0 ] 2>/dev/null || die "fw0_offset is invalid ($FW0_OFF)"

SRC_SIZE=$(wc -c < "$SRC" | tr -d ' ')
END=$((FW0_OFF + FW0_LEN))
[ "$END" -le "$SRC_SIZE" ] || die "fw0 range ($FW0_OFF+$FW0_LEN=$END) exceeds file size ($SRC_SIZE)"

# --- extract fw0 ----------------------------------------------------------
TMP=$(mktemp)
trap 'rm -f "$TMP"' EXIT
# tail -c +N is 1-based: start at byte FW0_OFF+1, take FW0_LEN bytes
tail -c +$((FW0_OFF + 1)) "$SRC" | head -c "$FW0_LEN" > "$TMP"

GOT_SIZE=$(wc -c < "$TMP" | tr -d ' ')
[ "$GOT_SIZE" = "$FW0_LEN" ] || die "extracted $GOT_SIZE bytes, expected $FW0_LEN"

# --- verify md5 -----------------------------------------------------------
GOT_MD5=$(md5sum "$TMP" | awk '{print $1}')
echo "    extracted    : $GOT_SIZE bytes, md5 $GOT_MD5"
if [ "$GOT_MD5" != "$EXPECT_MD5" ]; then
    echo "WARNING: md5 does not match the known-good RTL9086C firmware." >&2
    echo "         expected $EXPECT_MD5" >&2
    echo "         got      $GOT_MD5" >&2
    echo "         The file was still written, but it may not work." >&2
fi

# --- install --------------------------------------------------------------
mkdir -p "$(dirname "$OUT")"
cp "$TMP" "$OUT"
echo "==> Installed  : $OUT"
if [ "$GOT_MD5" = "$EXPECT_MD5" ]; then
    echo "==> OK: firmware matches the known-good RTL9086C image."
else
    echo "==> WARNING: firmware md5 mismatch (see above)."
fi
