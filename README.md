# rtw88 downstream 🐧
### This is a downstream repo with a primary purpose of supporting development, testing and maintenance for the Realtek rtw88 series of WiFi 5 drivers in the Linux kernel.

🌟 The code in this repo stays in sync with the `wireless-next` repository, with additional changes to accommodate kernel API changes over time.

📌 **Note**: The `wireless-next` repo contains the code set for the ***next*** kernel version. If kernel 6.X is out, kernel mainline repo is on 6.X+1-rcY, and `wireless-next` targets kernel 6.X+2 material.

---


## ⭐ RTL9086C (Weifu / SmartChip S9012P) support — added in this fork

This fork adds support for the **RTL9086C** SDIO WiFi chip (SDIO ID `02e7:9086`,
11n 2.4 GHz 1T1R), found in devices such as the **Tanix W2** (Amlogic S905W2)
TV box. This chip has **no official driver** in the mainline kernel or in
upstream `lwfinger/rtw88`, so this port fills that gap.

**Author of the RTL9086C support:** Michał Koczura, with AI assistance.

### What was added
- `rtw9086c.c`, `rtw9086c.h`, `rtw9086c_table.c`, `rtw9086c_table.h`,
  `rtw9086cs.c` — chip driver, register tables, SDIO glue.
- `rtw_9086_full.h` — register init table (derived from vendor MP dump).
- Hooks in `mac.c`, `sdio.c`, `fw.c`, `main.c`, `tx.c`, `rx.c`, `mac80211.c`
  for the vendor mailbox/UMSG command protocol and the custom firmware
  download path.
- DKMS entries for `rtw_9086c` / `rtw_9086cs`.

### Requirements
- Linux kernel **5.4+** with matching headers (same as upstream rtw88).
- The **proprietary firmware** `rtw9086c_fw.bin` — **NOT included** in this
  repo (vendor blob, not GPL). It can be **built automatically** from a vendor
  firmware image with [`firmware/extract_fw.sh`](firmware/extract_fw.sh); see
  [`firmware/README.md`](firmware/README.md) for details.
- On the Tanix W2 specifically, the SDIO WiFi needs a 32 kHz PWM clock and a
  GPIO reset line, which are handled by the device tree / board setup.

> **Full step-by-step guide:** see [`INSTALL.md`](INSTALL.md). On the Tanix W2,
> run `sudo ./install-tanix.sh` after building to power the chip (PWM) and load
> the modules in the correct order.

### Quick install (DKMS, recommended)
```bash
# 1. build the firmware from a vendor image (see firmware/README.md):
sudo ./firmware/extract_fw.sh /path/to/ram-fw-908x-old-r1549.bin
#    (or copy an existing rtw9086c_fw.bin to /lib/firmware/rtw88/)

# 2. build + install the driver via DKMS
sudo dkms add .
sudo dkms install rtw88/0.6

# 3. load
sudo modprobe rtw_core
sudo modprobe rtw_8723x
sudo modprobe rtw_sdio
sudo modprobe rtw_9086c
sudo modprobe rtw_9086cs
```

### Quick install (make)
```bash
make -j$(nproc)
sudo make install
sudo make install_fw   # only if rtw9086c_fw.bin is present in ./firmware/
sudo depmod -a
```

### Tested configuration & limitations

This driver was developed and verified on **one specific device**. It works
there; on other hardware it may need adjustments. Please read this before
expecting it to "just work".

#### Verified working configuration

| Item | Value |
|---|---|
| Device | Tanix W2 (Amlogic **S905W2**) TV box |
| WiFi chip | RTL9086C / Weifu / SmartChip **S9012P** (SDIO `02e7:9086`) |
| OS | Armbian / Debian 13 (Trixie), aarch64 |
| Kernel | **6.18.59-meson64** (built against matching headers) |
| Band / streams | 2.4 GHz only, 1T1R (802.11n) |
| Board power | PWM `pwmchip0/pwm0`, period 30541, duty 15270 |
| Reset line | GPIO54 (active-low, driven by the driver/SDIO stack) |
| Result | scan → associate → data → ping all working |

#### What is required (and not in this repo)

- **Firmware** `rtw9086c_fw.bin` — proprietary, **not** distributed here.
  Build it from a vendor image with [`firmware/extract_fw.sh`](firmware/extract_fw.sh)
  (see [`firmware/README.md`](firmware/README.md)). Without it the chip will
  not boot and WiFi will not work.
- **Board power (PWM)** — must be enabled before the driver loads. On the
  Tanix W2 this is automated by [`install-tanix.sh`](install-tanix.sh).

#### Will it work on *your* identical device?

If you have the **same board revision**, the **same kernel**, and you can
**obtain the firmware**, following [`INSTALL.md`](INSTALL.md) should work
(high chance, but not a guarantee). Things that can break it:

- **Different board revision** — PWM/GPIO/DTB values may differ; the chip may
  be wired differently. You may need to adjust the PWM channel/period/duty and
  the reset GPIO.
- **Different kernel version** — the modules must be rebuilt against your
  running kernel (`make ARCH=arm64 KERNELDIR=/lib/modules/$(uname -r)/build`).
  Pre-built `.ko` files will not load on a different kernel.
- **Different Armbian/DTB** — PWM and SDIO may be configured differently.
- **No firmware** — WiFi will not work at all.

#### Known limitations

- 2.4 GHz only, 1T1R (11n). No 5 GHz, no 11ac.
- One load per cold boot; avoid repeated `rmmod`/`insmod` in the same session.
- Tested only on the configuration above. Other S9012P-based devices are
  untested and may require board-specific tuning.
- The firmware is proprietary and must be supplied by the user.

#### Upstream status

This driver is **not** upstream. The RTL9086C is an SDIO+MCU design whose
radio is driven by proprietary firmware over a vendor mailbox, so large parts
of the support are reverse-engineered quirks rather than clean register
programming. For a technical breakdown of what is vendor-derived, why, and
what would need to change before this could be proposed for `wireless-next`,
see [`MAINLINE_NOTES.md`](MAINLINE_NOTES.md). Until then, treat this as an
out-of-tree / DKMS module.

---

## Compatibility
Compatible with **Linux kernel versions 5.4 and newer** as long as your distro hasn't modified any kernel APIs. RHEL and all distros based on RHEL will have modified kernel APIs and are unlikely to be compatible with this driver.


#### Supported Chipsets
- **PCIe**: RTL8723DE, RTL8812AE, RTL8814AE, RTL8821AE, RTL8821CE, RTL8822BE, RTL8822CE
- **SDIO**: RTL8723BS, RTL8723CS, RTL8723DS, RTL8821CS, RTL8822BS, RTL8822CS, **RTL9086C** (this fork)
- **USB** : RTL8723DU, RTL8811AU, RTL8811CU, RTL8812AU, RTL8812BU, RTL8812CU
- **USB** : RTL8814AU, RTL8821AU, RTL8821CU, RTL8822BU, RTL8822CU

---

## Issues 🚨
Report problems in Issues after you have checked the [Q&A](#qa) at bottom of this README.

⚠️ If you see a line such as:

`make[1]: *** /lib/modules/5.17.5-300.fc36.x86_64/build: No such file or directory.` **Stop.**

This indicates **you have NOT installed the kernel headers.** 

Use the following instructions for that step.

## Installation Guide

### Prerequisites 📋
Below are prerequisites for common Linux distributions __before__  installing this driver.

#### Ubuntu
```bash
sudo apt update && sudo apt upgrade
```
```bash
sudo apt install linux-headers-generic build-essential git
```

#### Fedora
```bash
sudo dnf update
```
```bash
sudo dnf install kernel-devel git
```

#### openSUSE
```bash
sudo zypper install make gcc kernel-devel kernel-default-devel git libopenssl-devel
```

#### Arch
```bash
sudo pacman -Syu
```
```bash
sudo pacman -Sy base-devel git linux-firmware
```
Remember to install the corresponding [kernel headers](https://archlinux.org/packages/?q=Headers+and+scripts+for+building+modules) which are also needed for compilation.

#### Raspberry Pi OS
```bash
sudo apt update && sudo apt upgrade
```
```bash
sudo apt install -y raspberrypi-kernel-headers build-essential git
```

---

### Installation Using DKMS 🔄
Installing this driver via DKMS is highly recommended, especially if Secure Boot is enabled on your machine. Using DKMS (Dynamic Kernel Module Support) ensures that the `rtw88` kernel modules are automatically rebuilt and re-signed whenever the Linux kernel is updated. Without DKMS, these drivers would stop working after each kernel update, requiring manual re-compilation and re-signing. DKMS should be available through your distribution’s package manager. You can learn more about DKMS [here](https://github.com/dell/dkms).

1. Install `dkms` and all its required dependencies using your preferred package manager.

2. Clone the `rtw88` GitHub repository
   ```
   git clone https://github.com/lwfinger/rtw88
   ```

3. Build, sign, and install the rtw88 driver
   ```
   cd rtw88
   ```
   ```
   sudo dkms install $PWD
   ```

4. Install the firmware necessary for the rtw88 driver
   ```
   sudo make install_fw
   ```

5. Copy the configuration file `rtw88.conf` to `/etc/modprobe.d/`
   ```
   sudo cp rtw88.conf /etc/modprobe.d/
   ```

6. Enroll the MOK (Machine Owner Key), this is needed **ONLY IF** Secure Boot is enabled on your machine.
   ```
   sudo mokutil --import /var/lib/dkms/mok.pub
   ```
   For Ubuntu-based distro users, run this command instead
   ```
   sudo mokutil --import /var/lib/shim-signed/mok/MOK.der
   ```
   
   Note: At this point, you will be requested to enter a password. Remember this password and re-enter it after rebooting your system in order to enroll your new MOK into your system's UEFI. Please see [this tutorial](https://github.com/dell/dkms?tab=readme-ov-file#secure-boot) for more details.


---

### Installation Using make🛠

You will need to rebuild and reinstall the driver manually after each kernel updates if you choose this way to install the driver. This method is **NOT RECOMMENDED** for systems with Secure Boot enabled.

```bash
git clone https://github.com/lwfinger/rtw88
```
```bash
cd rtw88
```
```bash
make
```
```bash
sudo make install
```
```bash
sudo make install_fw
```
```bash
sudo cp rtw88.conf /etc/modprobe.d/
```
---

### Installation for Arch-based Distros 🛠

This is the best way for Arch-based distro users to install this driver, one more step is required after running `makepkg -si` if Secure Boot is enabled on your machine: Enroll the MOK. Please see the step 6 in [Installation Using DKMS](#installation-using-dkms-) for details.

```bash
git clone https://aur.archlinux.org/rtw88-dkms-git.git
```
```bash
cd rtw88-dkms-git
```
```bash
makepkg -si
```
---

## Important Information
Below is important information for using this driver.

### 1. Blacklisting 🚫
The configuration file `rtw88.conf` in `/etc/modprobe.d/` will blacklist all in-kernel rtw88 drivers, however, it will not blacklist out-of-kernel vendor drivers. You will need to uninstall any out-of-kernel vendor drivers that you have installed that may conflict. 

### 2. Recovery Problems After Sleep/Hibernation 🛌
Some BIOSs have trouble changing power state from D3hot to D0. If you have this problem, run 

``` bash
sudo cp reload_rtw88.sh /usr/lib/systemd/system-sleep/
```

That script will unload the driver before sleep or hibernation, and reload it following resumption.

### 3. How To Load/Unload Kernel Modules (aka Drivers)🪛

The kernel modules for RTL8821CU are used to demonstrate here, you need to change the module name according to the chip that your Wi-Fi adapter uses.

This unloads the modules for RTL8821CU, due to some pecularities in the modprobe utility, two steps are required. If you are not sure the names of the loaded modules for your Wi-Fi adapter, run `lsmod | grep -i rtw`
```
sudo modprobe -r rtw_8821cu
sudo modprobe -r rtw_core

# This command will show nothing because the modules for RTL8821CU were unloaded.
lsmod | grep -i rtw
```

This loads the modules for RTL8821CU, only a single modprobe call is required.
```
sudo modprobe rtw_8821cu

# This command will show that the modules for RTL8821CU were loaded.
lsmod | grep -i rtw
rtw_8821cu             16384  0
rtw_usb                36864  1 rtw_8821cu
rtw_8821c              98304  1 rtw_8821cu
rtw_core              294912  2 rtw_usb,rtw_8821c
mac80211             1220608  2 rtw_usb,rtw_core
cfg80211             1064960  2 rtw_core,mac80211
```

### 4. How To Update The Driver Installed via DKMS

1. Remove the rtw88 driver and its source code.
   ```
   sudo dkms remove rtw88/0.6 --all
   ```
   ```
   sudo rm -r /usr/src/rtw88-0.6/
   ```

2. Run this command in the rtw88 source directory to pull the latest code 
   ```
   git pull
   ```

3. Build, sign, and install the rtw88 driver from the latest code
   ```
   sudo dkms install $PWD
   ```
---

## Q&A

### Q1: How to remove this driver if it doesn't work as expected?

For users who installed this driver via DKMS, run
```
sudo dkms remove rtw88/0.6 --all
```
```
sudo rm -rf /usr/src/rtw88-0.6
```
```
sudo rm -f /etc/modprobe.d/rtw88.conf
```

For users who installed this driver via `make`, run these commands in the rtw88 source directory and then the rtw88 driver will be unloaded and removed.

```
sudo make uninstall
```
```
sudo rm /etc/modprobe.d/rtw88.conf
```

For Arch-based distro users, run

```
sudo pacman -Rn rtw88-dkms-git
```

### Q2: My Wi-Fi adapter is plugged into a USB 3 port. How can I keep it in USB 2 mode to avoid potential interference in the 2.4 GHz band?
The module `rtw_usb` has a parameter named `switch_usb_mode` which can enable or disable USB mode switching, setting it to "n" will keep your adapter in USB 2 mode.

Steps:
1. Open /etc/modprobe.d/rtw88.conf with your preferred editor.
2. Change `switch_usb_mode=y` to `switch_usb_mode=n` in line 7.
3. Unplug the Wi-Fi adapter.
4. Reboot (or [unload the rtw88 drivers](#3-how-to-loadunload-kernel-modules-aka-drivers))
5. Plug your Wi-Fi adapter back in.

### Q3: My Wi-Fi adapter still doesn't work after installing this driver and `lsusb` shows it is in CD-ROM mode, what should I do?
Install `usb_modeswitch` which can switch your adapter from CD-ROM mode to Wi-Fi mode and then your Wi-Fi adapter should be in Wi-Fi mode after reboot.
