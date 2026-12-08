#!/usr/bin/env bash
set -euo pipefail

# 1. Hardware guard: only run on MacBookPro11,2
PRODUCT_NAME="$(cat /sys/class/dmi/id/product_name 2>/dev/null || true)"
if [[ "$PRODUCT_NAME" != "MacBookPro11,2" ]]; then
  echo "Skipping: hardware is '$PRODUCT_NAME' (expected MacBookPro11,2)."
  exit 0
fi

# 2. Apply runtime fix immediately if gpe06 is not already masked
GPE_FILE="/sys/firmware/acpi/interrupts/gpe06"
if [[ -w "$GPE_FILE" ]] || sudo test -e "$GPE_FILE"; then
  if ! sudo grep -q "masked" "$GPE_FILE" 2>/dev/null; then
    echo "Masking gpe06 at runtime..."
    echo "mask" | sudo tee "$GPE_FILE" >/dev/null
  fi
fi

# 3. Persist across reboots & UKI updates (idempotent)
PARAM="acpi_mask_gpe=0x06"

if [[ -f /etc/default/limine ]]; then
  # Omarchy default: Limine + UKI via limine-mkinitcpio / limine-update
  if ! grep -Eq "(^|[[:space:]\"'])${PARAM}([[:space:]\"']|$)" /etc/default/limine; then
    echo "Adding ${PARAM} to /etc/default/limine..."
    echo "KERNEL_CMDLINE[default]+=\" ${PARAM}\"" | sudo tee -a /etc/default/limine >/dev/null
    sudo limine-update
  else
    echo "${PARAM} already configured in /etc/default/limine."
  fi

elif [[ -f /etc/kernel/cmdline ]]; then
  # Fallback for UKI / systemd-boot using /etc/kernel/cmdline
  if ! grep -qw "$PARAM" /etc/kernel/cmdline; then
    echo "Adding ${PARAM} to /etc/kernel/cmdline..."
    sudo sed -i "s/\$/ ${PARAM}/" /etc/kernel/cmdline
    sudo mkinitcpio -P
  fi

elif [[ -f /etc/default/grub ]]; then
  # Fallback for GRUB
  if ! grep -qw "$PARAM" /etc/default/grub; then
    echo "Adding ${PARAM} to /etc/default/grub..."
    sudo sed -i "s/^GRUB_CMDLINE_LINUX_DEFAULT=\"/GRUB_CMDLINE_LINUX_DEFAULT=\"${PARAM} /" /etc/default/grub
    sudo grub-mkconfig -o /boot/grub/grub.cfg
  fi
else
  echo "Warning: No supported bootloader config found (/etc/default/limine, /etc/kernel/cmdline, or /etc/default/grub)." >&2
  exit 1
fi