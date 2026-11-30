#!/usr/bin/env bash
# Install the Nought Plymouth theme: matte black, the Ndot logo
# breathing, in place of the distro's own boot splash.
#
#   sudo ./scripts/install-plymouth.sh
#   sudo ./scripts/install-plymouth.sh --remove
#
# Needs plymouth itself, the "splash" kernel parameter, and an
# initramfs that actually includes it - each distro's own tool for
# that, so this speaks dracut (EndeavourOS's default) and falls back
# to mkinitcpio if that is what the machine has instead.
set -euo pipefail

ROOT="$(cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")/.." && pwd)"
THEME_SRC="$ROOT/plymouth/nought"
THEME_DIR=/usr/share/plymouth/themes/nought
GRUB_DEFAULT=/etc/default/grub

if [[ $EUID -ne 0 ]]; then
    echo "Root privileges required: sudo $0 $*" >&2
    exit 1
fi

rebuild_initramfs() {
    if command -v dracut >/dev/null 2>&1; then
        dracut --regenerate-all --force
    elif command -v mkinitcpio >/dev/null 2>&1; then
        mkinitcpio -P
    else
        echo "  FAIL: neither dracut nor mkinitcpio found - the initramfs was not rebuilt" >&2
        return 1
    fi
}

remove() {
    rm -rf "$THEME_DIR"
    # Scoped to the one line, and only the "splash" this script itself
    # adds - never "quiet" or anything else already in there before it
    # ran, and never any other line in the file.
    sed -i -E "/^GRUB_CMDLINE_LINUX_DEFAULT=/ s/ ?\bsplash\b//" "$GRUB_DEFAULT"
    grub-mkconfig -o /boot/grub/grub.cfg
    echo "Rebuilding the initramfs once more without the theme..."
    rebuild_initramfs
    echo
    echo "Removed $THEME_DIR and the \"splash\" parameter."
    echo "plymouth itself is left installed: sudo pacman -Rns plymouth to drop it too."
    exit 0
}

[[ "${1:-}" == "--remove" ]] && remove

if ! command -v plymouth >/dev/null 2>&1; then
    echo "Installing plymouth..."
    pacman -S --needed --noconfirm plymouth
fi

echo "Theme    : $THEME_DIR"
mkdir -p "$THEME_DIR"
cp "$THEME_SRC"/* "$THEME_DIR"/
chmod -R u=rwX,go=rX "$THEME_DIR"
plymouth-set-default-theme nought

if ! grep -qE '(^|[[:space:]])splash([[:space:]]|$)' "$GRUB_DEFAULT"; then
    sed -i -E "s/^(GRUB_CMDLINE_LINUX_DEFAULT=')([^']*)'/\1\2 splash'/" "$GRUB_DEFAULT"
    echo "Added \"splash\" to GRUB_CMDLINE_LINUX_DEFAULT"
fi

if ! grep -q "splash" "$GRUB_DEFAULT"; then
    echo "  FAIL: splash was not written into $GRUB_DEFAULT" >&2
    exit 1
fi

echo "Rebuilding the initramfs (plymouth has to actually be inside it)..."
rebuild_initramfs

echo "Rewriting the GRUB config..."
grub-mkconfig -o /boot/grub/grub.cfg

cat <<MSG

Done. Nothing changes until the next boot - this does not reboot you.
Check whenever you like; if the splash is wrong or missing, GRUB's
own menu still has the fallback initramfs entries to boot the old way.

To remove: sudo $0 --remove
MSG
