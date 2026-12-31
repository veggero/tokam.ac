#!/bin/bash
# make-iso.sh VERSION [--quick]: Tokamak ISO from the official KDE Linux ISO VERSION, out/VERSION/tokamak-kde-linux_VERSION.iso.
# The boot partition (signed UKIs) and the root partition (images/..._root-x86-64.erofs, the same bytes) are copied
# unchanged. Only the 10 MB live-session partition is rebuilt: it carries the Tokamak sysext, the live user logs in
# to the Tokamak session, and the installer puts the sysext and its updater on the installed system (build/iso-install.sh).
# Needs make-sysext.sh first.
# --quick: only a qcow2 on top of the ISO of VERSION that is already there, with the new live partition (out/VERSION/quick.qcow2),
# to check a new Tokamak for the same image in a VM without writing 9 GB.
set -euo pipefail
T=$(cd "$(dirname "$0")/.." && pwd)
V=$1; QUICK=${2:-}; OUT=$T/out/$V; I=$T/images
URL=https://kde-linux-images.s3.kde.org/testing/kde-linux_$V.iso
[ -f "$OUT/tokamak_$V.raw" ] || { echo "run make-sysext.sh $V first"; exit 1; }

# The official ISO's partitions, by range from its GPT; the root partition is the sysupdate erofs we already have.
[ -f "$I/$V-parts.json" ] || curl -sf -r 0-1048575 "$URL" | python3 -c '
import json, struct, sys
b = sys.stdin.buffer.read(); ss = 512
lba, n, sz = struct.unpack("<QII", b[ss + 72:ss + 88]); out = {}
for i in range(n):
    e = b[lba * ss + i * sz:lba * ss + (i + 1) * sz]
    if e[:16] == bytes(16): continue
    f, l = struct.unpack("<QQ", e[32:48]); out[e[56:128].decode("utf-16le").rstrip("\0")] = [f * ss, (l - f + 1) * ss]
json.dump(out, sys.stdout)' > "$I/$V-parts.json"
part() { python3 -c "import json; p = json.load(open('$I/$V-parts.json'))['$1']; print(p[0], p[0] + p[1] - 1, p[1])"; }
read -r a b n < <(part KDELinuxLive)
[ "$(stat -c %s "$I/kde-linux_${V}_root-x86-64.erofs")" = "$n" ] || { echo "root partition and erofs differ in size"; exit 1; }
for p in esp:esp KDELinuxLiveExt:live; do
  read -r a b n < <(part "${p%%:*}")
  f=$I/$V-${p#*:}.raw
  [ "$(stat -c %s "$f" 2>/dev/null)" = "$n" ] || curl -sf -r "$a-$b" -o "$f" "$URL"
done

W=$OUT/iso-work; rm -rf "$W"; mkdir -p "$W/repart"
cp "$I/$V-live.raw" "$W/live-orig.raw"
"$T/build/env.sh" "$V" fsck.erofs --extract=/mnt/out/iso-work/live-root /mnt/out/iso-work/live-orig.raw >/dev/null
L=$W/live-root
chmod -R u+w "$L"
install -Dm644 "$OUT/tokamak_$V.raw" "$L/usr/share/tokamak/tokamak.raw"
install -Dm755 "$T/build/iso-install.sh" "$L/usr/share/tokamak/iso-install.sh"
install -Dm755 "$T/build/calamares" "$L/usr/share/tokamak/calamares"   # the installer in the Tokamak style
sed -i 's|^Exec=calamares$|Exec=/usr/share/tokamak/calamares|' "$L/usr/share/applications/calamares.desktop"
grep -q '^Exec=/usr/share/tokamak/calamares$' "$L/usr/share/applications/calamares.desktop"
# Live session: merge the Tokamak sysext with the others and log in to it.
python3 - "$L/usr/lib/live-setup" <<'EOF'
import sys
p = sys.argv[1]; s = open(p).read()
link = 'ln -sf /run/extensions/live/usr/share/tokamak/tokamak.raw /run/extensions/tokamak.raw\n'
assert s.count('systemd-sysext refresh\n') == 1 and s.count('Session=plasma.desktop') == 1
s = s.replace('systemd-sysext refresh\n', link + 'systemd-sysext refresh\n').replace('Session=plasma.desktop', 'Session=tokamak.desktop')
open(p, 'w').write(s)
EOF
# Installer: iso-install.sh before it unmounts the target, which is ${ROOT} (this Calamares 3.4 leaves the older @@ROOT@@ as it is).
C=$L/usr/calamares/desktop
cat > "$C/modules/shellprocess@tokamak.conf" <<'EOF'
---
dontChroot: true
timeout: 1800
script:
    - sh /run/extensions/live/usr/share/tokamak/iso-install.sh ${ROOT}
EOF
python3 - "$C/settings.conf" <<'EOF'
import sys
p = sys.argv[1]; s = open(p).read()
assert s.count('    - shellprocess@uki\n') == 1 and s.count('- id: uki\n') == 1
s = s.replace('- id: uki\n', '- id: tokamak\n  module: shellprocess\n  config: shellprocess@tokamak.conf\n\n- id: uki\n')
s = s.replace('    - shellprocess@uki\n', '    - shellprocess@uki\n    - shellprocess@tokamak\n')
open(p, 'w').write(s)
EOF
"$T/build/env.sh" "$V" mkfs.erofs -zzstd --all-root -T0 --ignore-mtime /mnt/out/iso-work/live.raw /mnt/out/iso-work/live-root >/dev/null

if [ "$QUICK" = --quick ]; then
  Q=$OUT/quick.qcow2; rm -f "$Q"; b=$(realpath "$OUT/tokamak-kde-linux_$V.iso")
  python3 -I "$T/build/swap-live.py" "$b" "$W/live.raw" "$Q"
  rm -rf "$W"; ls -la "$Q"; exit 0
fi

# Same layout as kde-linux's mkosi.repart and build.sh, with the new live partition.
ln -f "$I/$V-esp.raw" "$W/esp.raw"; ln -f "$I/kde-linux_${V}_root-x86-64.erofs" "$W/root.raw"
printf '[Partition]\nType=esp\nCopyBlocks=/esp.raw\n' > "$W/repart/00-esp.conf"
printf '[Partition]\nType=root\nLabel=KDELinuxLive\nCopyBlocks=/root.raw\n' > "$W/repart/10-root.conf"
printf '[Partition]\nType=linux-generic\nLabel=KDELinuxLiveExt\nCopyBlocks=/live.raw\n' > "$W/repart/20-live.conf"
ISO=$OUT/tokamak-kde-linux_$V.iso; rm -f "$ISO" "$ISO.sha256"; touch "$ISO"   # publish.sh writes the checksum of the new ISO
"$T/build/env.sh" "$V" systemd-repart --no-pager --empty=allow --size=auto --dry-run=no --root=/mnt/out/iso-work \
  --definitions=/mnt/out/iso-work/repart --el-torito=true --el-torito-volume="TOKAMAK $V" --el-torito-publisher=Tokamak \
  "/mnt/out/$(basename "$ISO")"
s=$(stat -c %s "$ISO")
if [ $((s % 2048)) -ne 0 ]; then
  truncate -s $(( (s + 2047) / 2048 * 2048 )) "$ISO"; "$T/build/env.sh" "$V" sfdisk --relocate gpt-bak-std "/mnt/out/$(basename "$ISO")"
fi
rm -rf "$W"
ls -la "$ISO"
