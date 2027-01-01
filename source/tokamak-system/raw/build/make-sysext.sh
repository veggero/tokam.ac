#!/bin/bash
# make-sysext.sh VERSION: package out/VERSION/opt/tokamak as a systemd-sysext for KDE Linux VERSION,
# out/VERSION/tokamak_VERSION.raw. It only merges on that exact image (ID + VERSION_ID), since it is built against
# that image's libraries. Its number, TOKAMAK_RELEASE (the time it was made, UTC), tells it from others for the same image
# (build/release.py). It carries the updater that installed systems copy from it (build/updater/setup).
set -euo pipefail
T=$(cd "$(dirname "$0")/.." && pwd)
V=$1; OUT=$T/out/$V; R=$OUT/sysext-root
rm -rf "$R"; mkdir -p "$R/opt" "$R/usr/share/wayland-sessions" "$R/usr/lib/extension-release.d"
cp -al "$OUT/opt/tokamak" "$R/opt/tokamak"
install -Dm755 "$T/build/tokamak-session" "$R/opt/tokamak/libexec/tokamak-session"
# The OpenGL driver (build/mesa.sh), the check if it fits the computer, and drop-ins for the session's units
cp -al "$OUT/mesa" "$R/opt/tokamak/mesa"; install -m755 "$T/build/tokamak-mesa-check" "$R/opt/tokamak/libexec/"
cp -r "$T"/build/systemd-user/. "$R/opt/tokamak/lib/systemd/user/"
mkdir -p "$R/opt/tokamak/etc/xdg"
for f in "$T"/build/xdg/*; do cp --remove-destination "$f" "$R/opt/tokamak/etc/xdg/"; done   # the style's defaults
# The patched Qt (build/qt-build.sh): its libraries in front of the image's, by LD_LIBRARY_PATH and the RUNPATH of
# everything in /opt/tokamak. Same version, configuration and symbols as the image's Qt.
for f in "$OUT"/qt-overlay/usr/lib/libQt6*.so.*.*.*; do
  [ -e "$f" ] || continue
  n=$(basename "$f"); install -m755 "$f" "$R/opt/tokamak/lib/$n"; ln -sf "$n" "$R/opt/tokamak/lib/${n%.*.*}"
done
# The wizard of the first start is run from there by the login manager's autostart entry in the image.
[ ! -e "$R/opt/tokamak/lib/libexec/plasma-setup" ] || install -Dm755 "$R/opt/tokamak/lib/libexec/plasma-setup" "$R/usr/lib/plasma-setup"
[ ! -e "$R/opt/tokamak/lib/tmpfiles.d/plasma-setup-tmpfiles.conf" ] || install -Dm644 "$R"/opt/tokamak/lib/tmpfiles.d/plasma-setup-tmpfiles.conf -t "$R/usr/lib/tmpfiles.d"   # its home folder
# Built with the rest, but not in KDE Linux: a second "Login Screen" page, for SDDM, which isn't there, and a tool for icon artists.
rm -rf "$R"/opt/tokamak/{lib/plugins/plasma/kcms/systemsettings/kcm_sddm.so,share/applications/{kcm_sddm,org.kde.iconexplorer}.desktop,share/sddm,bin/{sddmthemeinstaller,iconexplorer}} \
  "$R"/opt/tokamak/{share/knsrcfiles/sddmtheme.knsrc,lib/kf6/kauth/kcmsddm_authhelper,share/dbus-1/system-services/org.kde.kcontrol.kcmsddm.service,share/dbus-1/system.d/org.kde.kcontrol.kcmsddm.conf}
# The login screen: its programs and colours. The sessions it offers are the ones in /usr.
rm -rf "$R/opt/tokamak/share/wayland-sessions"
install -m755 "$T/build/tokamak-login" "$R/opt/tokamak/libexec/"
mkdir -p "$R/opt/tokamak/etc/login" "$R/usr/lib/systemd/user"
cat "$T/build/xdg/kdeglobals" <(echo) <(sed -n '/^\[Color/,$p' "$R/opt/tokamak/share/color-schemes/TokamakLight.colors" | sed '/^\[General\]/,/^\[/{/^\[General\]/d;/^\[/!d}') > "$R/opt/tokamak/etc/login/kdeglobals"
cp -r "$T"/build/user-dropins/* "$R/usr/lib/systemd/user/"
[ ! -d "$OUT/office-usr" ] || cp -al "$OUT/office-usr/." "$R/usr/"   # build/libreoffice.py
mkdir -p "$R/usr/lib/tokamak" "$R/usr/bin" "$R/usr/lib/systemd/user/graphical-session.target.wants"
cp -r "$T/build/updater" "$R/usr/lib/tokamak/updater"
URL=${TOKAMAK_UPDATES_URL:-$(python3 -c "import json; print(json.load(open('$T/config.json'))['updates_url'])")}
sed -i "s|@URL@|$URL/v1|" "$R/usr/lib/tokamak/updater/defaults"
mv "$R/usr/lib/tokamak/updater/tokamakctl" "$R/usr/bin/tokamakctl"
install -m644 "$T"/build/user-units/* "$R/usr/lib/systemd/user/"
ln -s ../tokamak-restart.path "$R/usr/lib/systemd/user/graphical-session.target.wants/"
install -m644 "$T/build/tokamak.desktop" "$R/usr/share/wayland-sessions/tokamak.desktop"
N=${TOKAMAK_RELEASE:-$(date -u +%Y%m%d%H%M)}
printf 'ID=kde-linux\nVERSION_ID=%s\nARCHITECTURE=x86-64\nTOKAMAK_RELEASE=%s\nTOKAMAK_STACK=%s\n' "$V" \
  "$N" \
  "$(git -C "$(dirname "$(readlink -f "$0")")" rev-parse --short HEAD 2>/dev/null || echo unknown)" > "$R/usr/lib/extension-release.d/extension-release.tokamak"
rm -f "$OUT/tokamak_$V.raw"
# Every file has the date of the release, kept once for all of them (so deltas stay small): the lists of applications, icons, compiled QML
# and so on that KDE keeps in the home are made again when something in /opt/tokamak is newer than they are.
DATE=$(date -u -d "${N:0:8} ${N:8:2}:${N:10:2}" +%s)
"$T/build/env.sh" "$V" mkfs.erofs -zzstd,level=9 -C65536 -Eztailpacking --all-root -T$DATE --ignore-mtime -U 746f6b61-6d61-6b00-0000-000000000000 "/mnt/out/tokamak_$V.raw" /mnt/out/sysext-root
rm -rf "$R"
(cd "$OUT" && sha256sum "tokamak_$V.raw" > "tokamak_$V.raw.sha256")
ls -la "$OUT/tokamak_$V.raw"
