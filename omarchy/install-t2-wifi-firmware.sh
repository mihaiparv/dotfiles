#!/usr/bin/env bash
#
# Install Apple T2 Wi-Fi and Bluetooth firmware from a macOS recovery image
# when running on T2 hardware without an on-disk macOS volume.

set -euo pipefail

# Only run on Apple T2 Macs (PCI IDs 106b:1801 / 106b:1802)
if ! omarchy-hw-pci 106b:1801 106b:1802; then
  exit 0
fi

# Skip if T2 Broadcom Wi-Fi firmware is already installed
if compgen -G "/lib/firmware/brcm/brcmfmac*-pcie.apple*.bin*" >/dev/null; then
  exit 0
fi

echo "Apple T2 wireless firmware not found; installing from macOS recovery image..."

# firmware.sh -i get_from_online requires dmg2img (AUR) and exits if missing
omarchy pkg present dmg2img || omarchy pkg aur add dmg2img

tmp_script=$(mktemp)
trap 'rm -f "$tmp_script"' EXIT

curl -fsSL https://wiki.t2linux.org/tools/firmware.sh -o "$tmp_script"

# Pass -s sonoma to fetch-macOS-v2.py so recovery download is non-interactive,
# and run losetup -f with sudo since /dev/loop-control requires root/disk access.
sed -i \
  -e 's/python3 fetch-macOS-v2\.py$/python3 fetch-macOS-v2.py -s sonoma/' \
  -e 's/loopdev=\$(losetup -f/loopdev=$(sudo losetup -f/' \
  -e 's/sudo losetup -P "\${loopdev}"/sudo losetup -P "\/dev\/${loopdev}"/' \
  "$tmp_script"

sudo -v
bash "$tmp_script" -i get_from_online
