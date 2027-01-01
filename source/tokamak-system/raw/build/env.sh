#!/bin/bash
# env.sh VERSION CMD...: run CMD inside the KDE Linux root image VERSION (images/kde-linux_<VERSION>_root-x86-64.erofs),
# with the Tokamak clones at /mnt/src, per-version build dirs at /mnt/build, the output prefix at
# /opt/tokamak and a shared ccache at /mnt/ccache. The image is mounted read-only once; the container gets a throwaway overlay on top, so
# the image's own compilers, headers and libraries are exactly what KDE Linux VERSION ships.
set -euo pipefail
T=$(cd "$(dirname "$0")/.." && pwd)
V=$1; shift
IMG=$T/images/kde-linux_${V}_root-x86-64.erofs
MNT=$T/images/mnt-$V
OUT=$T/out/$V
[ -f "$IMG" ] || { echo "no image $IMG"; exit 1; }
mkdir -p "$MNT" "$OUT/opt/tokamak" "$T/work/build-$V" "$HOME/.cache/tokamak-ccache"
mountpoint -q "$MNT" || sudo mount -t erofs -o loop,ro "$IMG" "$MNT"
# The image stays read-only (outputs only go to the bind mounts), so bubblewrap is enough; no root inside.
# Network is shared for cargo (Rust parts of kdeplasma-addons and plasma-login-manager).
# The patched Qt (build/qt-build.sh) in place of the image's files of the same name, so everything is built against the Qt
# that the session runs with. QT_OVERLAY=0 leaves it out.
QO=(); if [ "${QT_OVERLAY:-1}" = 1 ] && [ -d "$OUT/qt-overlay" ]; then
  while IFS= read -r f; do QO+=(--ro-bind "$OUT/qt-overlay/$f" "/$f"); done < <(cd "$OUT/qt-overlay" && find . -type f | sed 's|^\./||')
fi
# ECM with packed relocations, startup sections and smaller QML code (build/ecm), and for qtdeclarative qtbase's helper for the order of functions.
QO+=(--ro-bind "$T/build/ecm/ECMQmlModule6.cmake" /usr/share/ECM/modules/ECMQmlModule6.cmake --ro-bind "$T/build/ecm/KDECompilerSettings.cmake" /usr/share/ECM/kde-modules/KDECompilerSettings.cmake)
[ ! -e "$T/repos/qtbase/cmake/QtFlagHandlingHelpers.cmake" ] || QO+=(--ro-bind "$T/repos/qtbase/cmake/QtFlagHandlingHelpers.cmake" /usr/lib/cmake/Qt6/QtFlagHandlingHelpers.cmake)
[ -z "${TESTS:-}" ] || QO+=(--ro-bind "$T/build/passwd" /etc/passwd --ro-bind "$T/build/group" /etc/group)   # dbus-daemon wants to know the user
[ -z "${GPU:-}" ] || QO+=(--dev-bind /dev/dri/renderD128 /dev/dri/renderD128 --ro-bind /sys /sys)   # KWin's tests draw; only the render node, never the screen
[ -z "${EXTRA:-}" ] || { read -ra X <<< "$EXTRA"; QO+=("${X[@]}"); }   # more mounts
exec systemd-run --user --scope --quiet -p CPUWeight=${TOK_CPUWEIGHT:-1000} -p IOWeight=500 -p MemoryMax=10G -p MemorySwapMax=2G \
  bwrap --ro-bind "$MNT" / --dev /dev --proc /proc --tmpfs /tmp --tmpfs /run --tmpfs /root --tmpfs /var/tmp \
  --ro-bind /etc/resolv.conf /etc/resolv.conf --unshare-all --share-net --die-with-parent \
  --tmpfs /opt --ro-bind "$MNT/opt/local" /opt/local --bind "$OUT/opt/tokamak" /opt/tokamak --tmpfs /mnt \
  --bind "$T/repos" /mnt/src --bind "$T/work/build-$V" /mnt/build --bind "$HOME/.cache/tokamak-ccache" /mnt/ccache \
  --ro-bind "$T/build" /mnt/tokamak --bind "$OUT" /mnt/out --ro-bind "$MNT" /mnt/image \
  --setenv HOME /root --setenv LANG C.UTF-8 "${QO[@]}" --setenv PATH /usr/bin ${JOBS:+--setenv JOBS $JOBS} "$@"
