#!/bin/bash
# Runs inside the KDE Linux root image (build/env.sh): builds the patched Qt modules (branch tokamak in /mnt/src/qtbase,
# /mnt/src/qtdeclarative, = the image's Qt version + the materials' Qt commits) with the image's configuration, and
# stages the libraries that the commits change in /mnt/out/qt-overlay/<same path as in the image>, plus the headers
# the commits change. Args: qtbase | qtdeclarative. qtdeclarative must run with qtbase's overlay bound (env.sh does it).
set -euo pipefail
export CCACHE_DIR=/mnt/ccache CCACHE_MAXSIZE=30G
r=$1; S=/mnt/src/$r; B=/mnt/build/$r; O=/mnt/out/qt-overlay; V=$(cd $S && git describe --tags --abbrev=0 | sed 's/^v//')
# Arch's makepkg flags (the image's /etc/makepkg.conf, without LTO), like the image's Qt was built with
eval "$(bash -c '. /etc/makepkg.conf; declare -p CFLAGS CXXFLAGS LDFLAGS')"; export CFLAGS CXXFLAGS LDFLAGS
[ "$V" = "$(sed -n 's/^#define QT_VERSION_STR "\(.*\)"/\1/p' /usr/include/qt6/QtCore/qconfig.h)" ] || { echo "image Qt is not $V"; exit 1; }
case $r in
qtbase) targets="Gui Widgets"; libs="Gui Widgets"
  # Arch's qt6-base options (KDE Linux takes Qt from Arch), checked below against the image's generated config headers.
  args="-DINSTALL_BINDIR=lib/qt6/bin -DINSTALL_PUBLICBINDIR=usr/bin -DINSTALL_LIBEXECDIR=lib/qt6 -DINSTALL_DOCDIR=share/doc/qt6
    -DINSTALL_ARCHDATADIR=lib/qt6 -DINSTALL_DATADIR=share/qt6 -DINSTALL_INCLUDEDIR=include/qt6 -DINSTALL_MKSPECSDIR=lib/qt6/mkspecs
    -DINSTALL_EXAMPLESDIR=share/doc/qt6/examples -DFEATURE_journald=ON -DFEATURE_libproxy=ON -DFEATURE_openssl_linked=ON
    -DFEATURE_system_sqlite=ON -DFEATURE_mimetype_database=OFF -DFEATURE_system_xcb_xinput=ON -DFEATURE_no_direct_extern_access=ON -DQT_USE_CCACHE=ON -DRenderDoc_INCLUDE_DIR=/mnt/src/3rd-renderdoc" ;;
qtdeclarative) targets="Quick QuickTemplates2 QuickWidgets"; libs="Quick QuickTemplates2 QuickWidgets"
  args="-DQT_USE_CCACHE=ON" ;;
esac
cmake -S $S -B $B -G Ninja -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX=/usr \
  -DQT_BUILD_TESTS=OFF -DQT_BUILD_EXAMPLES=OFF -DCMAKE_BUILD_WITH_INSTALL_RPATH=ON $args > $B.cmake.log 2>&1 || { tail -30 $B.cmake.log; exit 1; }
# Same features as the image's Qt, or the libraries are not binary compatible with the rest of it.
bad=0
for h in $(cd $B && find . -name 'qt*-config.h' -o -name 'qt*-config_p.h' | grep -v '/include/'); do
  n=$(basename $h); m=$(find /usr/include/qt6 -name $n | head -1); [ -n "$m" ] || continue
  diff -q <(grep -v '^ *$' $B/$h) <(grep -v '^ *$' $m) >/dev/null || { echo "DIFFERS $n"; diff $B/$h $m | head -10; bad=1; }
done
[ $bad = 0 ] || { echo "configuration differs from the image's Qt"; exit 1; }
ninja -C $B -j "${JOBS:-8}" $targets > $B.ninja.log 2>&1 || { grep -m10 -A6 'error' $B.ninja.log; exit 1; }
mkdir -p $O/usr/lib
for l in $libs; do
  f=$B/lib/libQt6$l.so.$V; [ -f $f ] || { echo "no $f"; exit 1; }
  strip --strip-unneeded -o $O/usr/lib/.libQt6$l.so.$V.new $f && mv $O/usr/lib/.libQt6$l.so.$V.new $O/usr/lib/libQt6$l.so.$V   # a new file: builds running now keep theirs
  # Same libraries needed and RUNPATH as the image's
  cmp -s <(objdump -p $f | grep -E 'NEEDED|SONAME|RUNPATH') <(objdump -p /mnt/image/usr/lib/libQt6$l.so.$V | grep -E 'NEEDED|SONAME|RUNPATH') \
    || { echo "dynamic section of $l differs:"; diff <(objdump -p $f | grep -E 'NEEDED|SONAME|RUNPATH') <(objdump -p /mnt/image/usr/lib/libQt6$l.so.$V | grep -E 'NEEDED|SONAME|RUNPATH'); exit 1; }
  # Every symbol the image's library exports (without LTO a few inline functions are exported in addition)
  missing=$(comm -13 <(nm -D --defined-only $f | awk '{print $3}' | sort) <(nm -D --defined-only /mnt/image/usr/lib/libQt6$l.so.$V | awk '{print $3}' | sort))
  [ -z "$missing" ] || { echo "$l lacks symbols of the image's: $missing" | head -5; exit 1; }
done
# Headers the commits change, in their installed place.
for f in $(cd $S && git diff --name-only --diff-filter=AM v$V..HEAD -- 'src/*.h'); do
  n=$(basename $f); m=$(find /usr/include/qt6 -name $n -not -path '*/QtQml*/*' | head -2)
  [ "$(echo "$m" | wc -l)" = 1 ] && [ -n "$m" ] || { echo "header $n: found '${m//$'\n'/ }'"; exit 1; }
  install -Dm644 $S/$f $O$m
done
(cd $O && find . -type f | sort)
echo "=== $r done"
