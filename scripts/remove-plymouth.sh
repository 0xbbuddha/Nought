#!/usr/bin/env bash
# Take the old Nought boot splash back off a machine that installed it.
# The theme itself is gone from this repo: it never booted reliably, and
# a text boot is the honest default.
#
#   sudo ./scripts/remove-plymouth.sh
#
# Removes /usr/share/plymouth/themes/nought, every "splash" from
# GRUB_CMDLINE_LINUX_DEFAULT, and rebuilds the initramfs and GRUB config.
# plymouth the package is left alone: sudo pacman -Rns plymouth for that.
set -euo pipefail

THEME_DIR=/usr/share/plymouth/themes/nought
GRUB_DEFAULT=/etc/default/grub

if [[ $EUID -ne 0 ]]; then
    echo "Root privileges required: sudo $0 $*" >&2
    exit 1
fi

rebuild_initramfs() {
    if command -v dracut >/dev/null 2>&1; then
        # Not --regenerate-all: on a GRUB system whose dracut config
        # also knows how to build a UEFI unified image, that targets
        # /boot/efi/<machine-id>/<kver>/ - which does not exist unless
        # sd-boot's own layout was set up, and fails for every kernel.
        # This is the same plain-file target EndeavourOS's own pacman
        # hook (/usr/share/libalpm/scripts/dracut-install) builds, and
        # the one GRUB's config already points at.
        local moddir pkgbase kver
        for moddir in /usr/lib/modules/*; do
            [[ -f "$moddir/pkgbase" ]] || continue
            pkgbase="$(<"$moddir/pkgbase")"
            kver="${moddir##*/}"
            echo "  Building initramfs for $pkgbase ($kver)..."
            dracut --force --hostonly --no-hostonly-cmdline \
                "/boot/initramfs-${pkgbase}.img" "$kver"
            dracut --force --no-hostonly \
                "/boot/initramfs-${pkgbase}-fallback.img" "$kver"
        done
    elif command -v mkinitcpio >/dev/null 2>&1; then
        mkinitcpio -P
    else
        echo "  FAIL: neither dracut nor mkinitcpio found - the initramfs was not rebuilt" >&2
        return 1
    fi
}

THEME_DIR_PRESENT=false
[[ -d "$THEME_DIR" ]] && THEME_DIR_PRESENT=true
rm -rf "$THEME_DIR"

# If nought was the default, plymouth would fall back to nothing at all;
# point it at the stock theme in case the package stays installed.
if $THEME_DIR_PRESENT && command -v plymouth-set-default-theme >/dev/null 2>&1; then
    plymouth-set-default-theme bgrt || true
fi

# Scoped to the one line. /g: an older install could write it twice.
sed -i -E "/^GRUB_CMDLINE_LINUX_DEFAULT=/ { s/ ?\bsplash\b//g }" "$GRUB_DEFAULT"

echo "Rebuilding the initramfs..."
rebuild_initramfs
echo "Rewriting the GRUB config..."
grub-mkconfig -o /boot/grub/grub.cfg

echo
echo "Plymouth theme and \"splash\" removed. Takes effect on the next boot."
echo "plymouth itself is left installed: sudo pacman -Rns plymouth to drop it too."
