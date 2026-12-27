#!/usr/bin/env bash
# Shinobi boot animation (GRUB + mkinitcpio + Plymouth).  sudo bash install.sh [--undo]
set -euo pipefail
R=${ROOT:-}                       # only used for testing
here=$(cd "$(dirname "$0")" && pwd)
bak="$R/var/backups/shinobi-boot"
mk="$R/etc/mkinitcpio.conf"
grub="$R/etc/default/grub"
[ -n "$R" ] || [ "$(id -u)" = 0 ] || { echo "Run with sudo: sudo bash $0"; exit 1; }

rebuild() {
    mkinitcpio -P
    grub-mkconfig -o "$R/boot/grub/grub.cfg"
}

if [ "${1:-}" = "--undo" ]; then
    [ -d "$bak" ] || { echo "No backup found."; exit 1; }
    cp "$bak/mkinitcpio.conf" "$mk"
    cp "$bak/grub" "$grub"
    old=$(cat "$bak/old-theme")
    [ -z "$old" ] || plymouth-set-default-theme "$old"
    rebuild
    echo "Previous settings restored."
    exit 0
fi

for c in plymouth-set-default-theme mkinitcpio grub-mkconfig; do
    command -v $c >/dev/null || { echo "$c not found."; exit 1; }
done
grep -qE '^HOOKS=\(.*\bplymouth\b' "$mk" || { echo "Add plymouth to HOOKS in /etc/mkinitcpio.conf first."; exit 1; }
grep -qE "^GRUB_CMDLINE_LINUX_DEFAULT=[\"']" "$grub" || { echo "GRUB_CMDLINE_LINUX_DEFAULT not found."; exit 1; }
free=$(df -Pm "$R/boot" | awk 'NR==2{print $4}')
[ "$free" -ge 60 ] || { echo "Not enough space on /boot (${free} MB). Nothing was changed."; exit 1; }

# backups (made once, so running again keeps the originals)
if [ ! -d "$bak" ]; then
    mkdir -p "$bak"
    cp "$mk" "$bak/mkinitcpio.conf"
    cp "$grub" "$bak/grub"
    plymouth-set-default-theme > "$bak/old-theme" || true
    img="$R/boot/initramfs-linux.img"
    if [ -f "$img" ]; then
        cp "$img" "$bak/initramfs-linux.img"
        need=$(( $(du -m "$img" | cut -f1) + 90 ))
        [ "$free" -ge "$need" ] && cp "$img" "$img.bak"
    fi
fi

trap 'echo; echo "Something failed. DO NOT REBOOT. Check the output, or run: sudo bash $0 --undo"' ERR
dest="$R/usr/share/plymouth/themes/shinobi"
mkdir -p "$dest"
cp "$here"/theme/* "$dest/"

# plymouth must come after base/systemd
sed -i -E 's/^HOOKS=\(plymouth base systemd /HOOKS=(base systemd plymouth /' "$mk"
# "splash" turns the animation on
grep -qE '^GRUB_CMDLINE_LINUX_DEFAULT=.*\bsplash\b' "$grub" ||
    sed -i -E "s/^(GRUB_CMDLINE_LINUX_DEFAULT=([\"'])[^\"']*)\2/\1 splash\2/" "$grub"

plymouth-set-default-theme shinobi
rebuild
echo
echo "Done. Reboot to see it."
