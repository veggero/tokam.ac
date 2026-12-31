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
printf 'ID=kde-linux\nVERSION_ID=%s\nARCHITECTURE=x86-64\nTOKAMAK_RELEASE=%s\nTOKAMAK_STACK=%s\n' "$V" \
  "${TOKAMAK_RELEASE:-$(date -u +%Y%m%d%H%M)}" \
  "$(git -C "$(dirname "$(readlink -f "$0")")" rev-parse --short HEAD 2>/dev/null || echo unknown)" > "$R/usr/lib/extension-release.d/extension-release.tokamak"
rm -f "$OUT/tokamak_$V.raw"
"$T/build/env.sh" "$V" mkfs.erofs -zzstd,level=9 -C65536 -Eztailpacking --all-root -T0 --ignore-mtime -U 746f6b61-6d61-6b00-0000-000000000000 "/mnt/out/tokamak_$V.raw" /mnt/out/sysext-root
rm -rf "$R"
(cd "$OUT" && sha256sum "tokamak_$V.raw" > "tokamak_$V.raw.sha256")
ls -la "$OUT/tokamak_$V.raw"
