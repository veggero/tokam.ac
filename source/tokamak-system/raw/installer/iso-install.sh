#!/bin/sh
# iso-install.sh ROOT: run by the Tokamak ISO's installer (Calamares, outside the chroot, just before it unmounts the target ROOT;
# ROOT/usr is the KDE Linux image being installed). Puts the Tokamak of the live session on the installed system, with the updater
# that keeps the two together (build/updater), and makes it the default session.
set -eux
R=$1
S=$(dirname "$0")
V=$(. "$R/usr/lib/os-release"; echo "$IMAGE_VERSION")
N=$(sed -n 's/^TOKAMAK_RELEASE=//p' /usr/lib/extension-release.d/extension-release.tokamak)
D=$R/var/lib/tokamak
mkdir -p "$D/tokamak-$V.raw.v"
install -m644 "$S/tokamak.raw" "$D/tokamak-$V.raw"
ln "$D/tokamak-$V.raw" "$D/tokamak-$V.raw.v/tokamak-${V}_$N.raw"
/usr/lib/tokamak/updater/setup "$R"

# The login screen proposes Tokamak. Session settings changed later in System Settings (/etc/plasmalogin.conf) win over this.
mkdir -p "$R/etc/plasmalogin.conf.d"
printf '[Greeter]\nPreselectedSession=tokamak.desktop\n' > "$R/etc/plasmalogin.conf.d/tokamak.conf"
# The installer has written "Session=plasma" there for automatic login.
[ ! -e "$R/etc/plasmalogin.conf" ] || sed -i 's/^Session=plasma$/Session=tokamak/' "$R/etc/plasmalogin.conf"

# The name of the installed partition. KDE Linux boots from "the" partition of type "Linux root" on the disk; if another distribution
# has one too, systemd takes the one whose name sorts last, and the installer's has no name: the computer then tried to start from the
# other one (ext4: "Unknown parameter 'subvol'"). Digits sort after letters. Nothing else on the disk changes.
name_partition() {
  dev=$(findmnt -nvo SOURCE "$R") || return
  part=$(lsblk -nspro NAME,TYPE "$dev" | sed 's/^[^/]*//' | awk '$2 == "part" { print $1; exit }')   # below LUKS
  [ -n "$part" ] || return
  sfdisk --no-reread --part-label "/dev/$(lsblk -ndo PKNAME "$part")" "$(cat "/sys/class/block/${part##*/}/partition")" "99999-tokamak"
}
name_partition || echo "iso-install.sh: the partition keeps its name"
