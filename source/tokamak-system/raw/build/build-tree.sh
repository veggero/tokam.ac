#!/bin/bash
# Runs inside the KDE Linux root image (build/env.sh): builds every repo of the Tokamak stack that has fixes, in
# dependency order, into /opt/tokamak against the image's own /usr. Sources /mnt/src/<repo> (branch tokamak), build dirs
# /mnt/build/<repo>, ccache /mnt/ccache. Args: repos to build (default: all in ORDER that exist in /mnt/src), or --list to
# print them in build order (build/build-all.sh runs them in lanes), or --order base|pim for the two lists below.
set -euo pipefail
PREFIX=/opt/tokamak
export CCACHE_DIR=/mnt/ccache CCACHE_MAXSIZE=30G CCACHE_SLOPPINESS=pch_defines,time_macros
# Frameworks and libraries first, then what uses them. Anything not listed is built last, alphabetically.
BASE="plasma-wayland-protocols layer-shell-qt kcodecs kitemmodels kitemviews sonnet kwidgetsaddons kcoreaddons karchive ki18n kconfig kguiaddons kcolorscheme kwindowsystem kcompletion kauth kidletime kdbusaddons kglobalaccel solid kholidays breeze-icons kiconthemes
kjobwidgets kconfigwidgets kpackage kdeclarative kdecoration cxx-rust-cssparser kirigami kirigami-addons ksvg knotifications kstatusnotifieritem kservice kwallet kbookmarks kxmlgui kio knewstuff kcmutils ktexteditor baloo kded kquickcharts qqc2-desktop-style krunner
networkmanager-qt modemmanager-qt kuserfeedback bluez-qt pulseaudio-qt plasma-activities kactivitymanagerd plasma5support union libplasma libkscreen
kglobalacceld libksysguard kscreenlocker breeze kwin kpipewire plasma-workspace plasma-desktop"
PIM="xapian-core kmime kdav ktexttemplate ksmtp kmbox qgpgme libkleo grantleetheme kldap kimap ktextaddons libkdepim kcalutils kidentitymanagement kmailtransport
akonadi akonadi-mime akonadi-contacts akonadi-search pimcommon akonadi-calendar kdepim-addons libksieve mimetreeparser libkgapi kdepim-runtime kmail-account-wizard merkuro
tokamak-office"
case "$*" in "--order base") echo $BASE; exit 0;; "--order pim") echo $PIM; exit 0;; esac
ORDER="$BASE $PIM"
all=$(tr "\n" " " < /mnt/src/BUILD)   # written by stack.py integrate: repos with changes
LIST=; [ "${1:-}" = --list ] && { LIST=1; shift; }
want=${*:-$all}
list=""; failed=""
for r in $ORDER $(echo "$all" | sort); do
  [[ " $want " == *" $r "* && " $list " != *" $r "* && -d /mnt/src/$r ]] && list="$list $r"
done
[ -n "$LIST" ] && { echo "$list"; exit 0; }
export PATH=$PREFIX/bin:$PATH CMAKE_PREFIX_PATH=$PREFIX
# A library of ours that failed in an earlier round was found in /usr instead, and the cache remembers it: forget it.
forget_stock() {
  local c=/mnt/build/$r/CMakeCache.txt x p
  [ -f "$c" ] || return 0
  for x in $(sed -nE 's|^[^:]+_DIR:PATH=/usr/lib/cmake/([^/]+)$|\1|p' "$c"); do
    p=$(grep -lF "/lib/cmake/$x/" /mnt/build/*.files | head -1) || true; p=${p##*/}; p=${p%.files}
    if [ -n "$p" ] && [[ " $(echo $ORDER) " == *" $p "*" $r "* ]]; then sed -i "\|^[^:]*_DIR:PATH=/usr/lib/cmake/$x\$|d" "$c"; echo "  $x: ours from $p"; fi
  done
}
# A repo that comes before $r changed a header, a CMake file or a D-Bus interface after $r was built.
stale() {
  local p
  for p in $ORDER $(echo "$all" | xargs -n1 | sort); do
    [ "$p" = "$r" ] && return 1
    [ /mnt/build/$p.interface -nt /mnt/build/$r.built ] && return 0
  done
  return 1
}
configure() {
  cmake -S /mnt/src/$r -B /mnt/build/$r -G Ninja -DCMAKE_INSTALL_PREFIX=$PREFIX -DCMAKE_BUILD_TYPE=Release \
    -DBUILD_TESTING=OFF -DBUILD_PYTHON_BINDINGS=OFF -DBUILD_QT5=OFF -DKDE_INSTALL_USE_QT_SYS_PATHS=OFF -DCMAKE_C_COMPILER_LAUNCHER=ccache \
    -DCMAKE_CXX_COMPILER_LAUNCHER=ccache -DPAM_OS_CONFIGURATION=kde-linux $(cat /mnt/tokamak/cmake-args/$r 2>/dev/null) \
    > /mnt/build/$r.cmake.log 2>&1
}
for r in $list; do
  echo "=== $r"
  # Same sources as when it was last built here, and nothing it can build against changed since: nothing to do.
  state="$(git -C /mnt/src/$r rev-parse HEAD) $(git -C /mnt/src/$r status --porcelain -uno | sha1sum | cut -c1-12) $({ cat /mnt/tokamak/cmake-args/$r 2>/dev/null || true; } | sha1sum | cut -c1-12)"
  if [ "$(cat /mnt/build/$r.built 2>/dev/null)" = "$state" ] && ! stale; then echo "  unchanged"; continue; fi
  begin=$(mktemp -p /mnt/build)
  forget_stock
  # A failed configure is tried once more without the old cache: it may be damaged or point to libraries of an earlier round.
  configure || { rm -rf "/mnt/build/${r:?}/CMakeCache.txt" "/mnt/build/${r:?}/CMakeFiles"; configure; } \
    || { echo "FAILED cmake $r"; grep -m5 -A6 'CMake Error' /mnt/build/$r.cmake.log; failed="$failed $r"; continue; }
  # Installed through DESTDIR: KAuth helpers' polkit and D-Bus system files go to fixed /usr paths. Only /opt/tokamak
  # is kept; those system pieces stay the stock ones on KDE Linux (listed in /mnt/build/$r.outside).
  rm -rf /mnt/build/stage-$r
  if ninja -j "${JOBS:-16}" -C /mnt/build/$r -k 0 > /mnt/build/$r.ninja.log 2>&1 \
     && DESTDIR=/mnt/build/stage-$r ninja -C /mnt/build/$r install >> /mnt/build/$r.ninja.log 2>&1; then
    # Files an earlier build of this repo installed and this one no longer has (e.g. a fix that added them left).
    (cd /mnt/build/stage-$r$PREFIX && find . ! -type d | sort) > /mnt/build/$r.files.new
    if [ -f /mnt/build/$r.files ]; then
      comm -23 /mnt/build/$r.files /mnt/build/$r.files.new | while read -r f; do unlink "${PREFIX:?}/$f" || true; done
    fi
    mv /mnt/build/$r.files.new /mnt/build/$r.files
    (cd /mnt/build/stage-$r$PREFIX && find include lib/cmake share/dbus-1 lib/qt6/mkspecs share/plasma-wayland-protocols -type f 2>/dev/null) | while read -r f; do
      cmp -s "/mnt/build/stage-$r$PREFIX/$f" "$PREFIX/$f" || { touch /mnt/build/$r.interface; break; }
    done || true
    cp -a --remove-destination /mnt/build/stage-$r$PREFIX/. $PREFIX/
    (cd /mnt/build/stage-$r && find . -path ./opt -prune -o -type f -print) > /mnt/build/$r.outside
    # QML isn't compiled for most of Plasma, so two fixes that merged cleanly can still break a file (e.g. a property
    # set twice) and only fail at runtime. Compile every QML file the Tokamak commits touch, to bytecode, to catch it.
    : > /mnt/build/$r.qml.log
    for q in $(git -C /mnt/src/$r diff --name-only --diff-filter=AM origin/master...HEAD -- '*.qml'); do
      (cd /tmp && /usr/lib/qt6/qmlcachegen --only-bytecode --resource-path "/$q" -o /tmp/qmlcheck.cpp "/mnt/src/$r/$q") \
        >> /mnt/build/$r.qml.log 2>&1 || true
    done
    if grep -q 'error' /mnt/build/$r.qml.log; then
      echo "FAILED qml $r"; grep -m10 'error' /mnt/build/$r.qml.log; failed="$failed $r"
    else
      echo "$state" > /mnt/build/$r.built; touch -r "$begin" /mnt/build/$r.built
    fi
  else
    echo "FAILED build $r"; grep -m10 -E -A6 ' error|error:|CMake Error' /mnt/build/$r.ninja.log; failed="$failed $r"
  fi
  rm -rf /mnt/build/stage-$r "$begin"
done
# The file types of our apps, one file each: KService reads only those, so without them no app is found for a type of ours.
update-mime-database "$PREFIX/share/mime" || failed="$failed mime"
# Keep going past failures so one run shows all of them.
echo "$failed" | xargs -n1 > /mnt/build/FAILED 2>/dev/null || true
[ -z "$failed" ] && echo "=== done" || { echo "=== failed:$failed"; exit 1; }
