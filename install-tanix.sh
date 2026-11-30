#!/bin/sh
# install-tanix.sh - bring up the RTL9086C (Weifu / SmartChip S9012P) WiFi
# on a Tanix W2 (Amlogic S905W2) running Armbian / Debian.
#
# This script does the board-specific steps that are NOT part of the driver
# source: it powers the WiFi chip via PWM, loads mac80211, and inserts the
# rtw88 modules in the correct order.
#
# It does NOT build the modules and does NOT install the firmware.
#   - Build first:   make ARCH=arm64 KERNELDIR=/lib/modules/$(uname -r)/build -j4
#   - Firmware:      /lib/firmware/rtw88/rtw9086c_fw.bin  (see firmware/README.md)
#
# Usage:  sudo ./install-tanix.sh [path-to-built-modules]
#         (default module path: the directory this script lives in)
#
# Tested on: kernel 6.18.59-meson64, Armbian Debian 13 (Trixie), aarch64.

set -e

MODDIR="${1:-$(cd "$(dirname "$0")" && pwd)}"

# --- board-specific power (PWM) -------------------------------------------
# The RTL9086C on the Tanix W2 is powered through a PWM channel.
# pwmchip0 (fe05c000.pwm), channel 0, period 30541 ns, duty 15270 ns.
PWMCHIP=/sys/class/pwm/pwmchip0
PWMPERIOD=30541
PWMDUTY=15270

echo "==> Powering WiFi chip via PWM ($PWMCHIP/pwm0)"
if [ ! -d "$PWMCHIP" ]; then
    echo "ERROR: $PWMCHIP not found. Is the PWM driver loaded?" >&2
    echo "       (check: ls /sys/class/pwm/)" >&2
    exit 1
fi

# export pwm0 if not already exported
if [ ! -d "$PWMCHIP/pwm0" ]; then
    echo 0 > "$PWMCHIP/export" 2>/dev/null || true
    sleep 0.2
fi

echo "$PWMPERIOD" > "$PWMCHIP/pwm0/period"
echo "$PWMDUTY"   > "$PWMCHIP/pwm0/duty_cycle"
echo 1            > "$PWMCHIP/pwm0/enable"
echo "    period=$PWMPERIOD duty=$PWMDUTY enable=1"

# NOTE: GPIO54 is the chip RESET line (active-low) and is driven by the
# driver/SDIO stack automatically. Do not toggle it manually.

# --- firmware (extract from vendor image if missing) ----------------------
# The RTL9086C firmware is a proprietary vendor blob and is not shipped with
# this driver. If it is not already installed, try to build it from a vendor
# firmware image (ram-fw-908x*.bin) using firmware/extract_fw.sh.
FW=/lib/firmware/rtw88/rtw9086c_fw.bin
if [ ! -f "$FW" ]; then
    echo "==> Firmware $FW not found, attempting extraction"
    EXTRACT="$(cd "$(dirname "$0")" && pwd)/firmware/extract_fw.sh"
    if [ -x "$EXTRACT" ]; then
        if "$EXTRACT"; then
            echo "    firmware installed via extract_fw.sh"
        else
            echo "WARNING: firmware extraction failed." >&2
            echo "         Provide $FW manually (see firmware/README.md)." >&2
        fi
    else
        echo "WARNING: $EXTRACT not found; cannot auto-extract firmware." >&2
        echo "         Provide $FW manually (see firmware/README.md)." >&2
    fi
else
    echo "==> Firmware present: $FW"
fi

# --- load mac80211 (not autoloaded on a fresh system) ---------------------
echo "==> Loading mac80211"
modprobe mac80211 2>/dev/null || true

# --- insert rtw88 modules in the correct order ----------------------------
echo "==> Inserting rtw88 modules from $MODDIR"
for m in rtw_core rtw_8723x rtw_sdio rtw_9086c rtw_9086cs; do
    if lsmod | grep -q "^${m} "; then
        echo "    $m already loaded"
        continue
    fi
    if [ ! -f "$MODDIR/${m}.ko" ]; then
        echo "ERROR: $MODDIR/${m}.ko not found. Build the modules first." >&2
        exit 1
    fi
    insmod "$MODDIR/${m}.ko"
    echo "    loaded $m"
done

# --- wait for wlan0 -------------------------------------------------------
echo "==> Waiting for wlan0"
i=0
while [ $i -lt 20 ]; do
    if ip link show wlan0 >/dev/null 2>&1; then
        echo "    wlan0 is up:"
        ip link show wlan0 | head -2
        echo "==> Done. WiFi interface ready."
        exit 0
    fi
    i=$((i + 1))
    sleep 0.5
done

echo "ERROR: wlan0 did not appear. Check 'dmesg | tail -40'." >&2
echo "Common causes:" >&2
echo "  - firmware missing: /lib/firmware/rtw88/rtw9086c_fw.bin" >&2
echo "  - PWM not applied (chip unpowered)" >&2
echo "  - modules built for a different kernel version" >&2
exit 1
