#!/bin/bash
# SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
# SPDX-License-Identifier: GPL-2.0-or-later
#
# The application on a screen of its own (a headless KWin with Tokamak's style, see tokamak.sh), with
# pointer and keys. STAGE names it, so that several can be up at once.
#   stage.sh start [WIDTH HEIGHT [SCALE]]    stage.sh stop      (OUTPUTS=2: two screens beside each other; WALLPAPER: another picture)
#   stage.sh look light|dark|breeze|breezedark    the style and the colours, for what starts from now on
#   stage.sh run [ARGUMENTS…]                starts the application (BUILD: another build folder), ending the one before
#   stage.sh do CMD…                         kfake's: move X Y, click [right], dclick, down/up left, wheel N, key NAME, keys ctrl+NAME, type TEXT, sleep MS
#   stage.sh shot FILE.png                   the whole screen, in its pixels
#   stage.sh log [LINES]                     what the application printed
#   stage.sh env CMD…                        any command there
# TRACE=1 prints all LibreOffice says; LIVE=1 takes the QML from views/ as it is now, without compiling it.
set -u
here=$(dirname "$(dirname "$(readlink -f "$0")")")
# Each checkout has its own, unless told.
name=${STAGE:-$(basename "$here")}
dir=$HOME/.cache/tokamak-office/stage-$name
unit=office-stage-$name
fake=$HOME/kde/tools/kfake/kfake
mkdir -p "$dir"
tokamak="$here/tools/tokamak.sh"
inside() { env -u DISPLAY WAYLAND_DISPLAY="office-$name" DBUS_SESSION_BUS_ADDRESS="$(cat "$dir/bus")" QT_QPA_PLATFORM=wayland XDG_CURRENT_DESKTOP=KDE KDE_SESSION_VERSION=6 KDE_FULL_SESSION=true \
    QSG_DISTANCEFIELD_ANTIALIASING=gray TOKAMAKOFFICE_ENGINE_LOG=1 ${TRACE:+TOKAMAKOFFICE_TRACE=1} ${LIVE:+TOKAMAKOFFICE_VIEWS="$here/views"} \
    XDG_CONFIG_HOME="$dir/config" XDG_DATA_HOME="$dir/data" XDG_CACHE_HOME="$dir/cache" XDG_STATE_HOME="$dir/state" LIBGL_ALWAYS_SOFTWARE=${SOFTWARE:-0} "$tokamak" "$@"; }
# Without a session: KWin reads it as it starts.
aside() { XDG_CONFIG_HOME="$dir/config" XDG_CACHE_HOME="$dir/cache" QT_QPA_PLATFORM=offscreen dbus-run-session "$tokamak" "$@" >/dev/null 2>&1; }
set_() { "$tokamak" kwriteconfig6 --file "$dir/config/$1" --group "$2" --key "$3" "$4"; }
look() {
    local style=Union icons=tokamak colors=TokamakLight accent=#3f8ae6
    case $1 in
    dark) colors=TokamakDark accent=#734ae8 ;;
    breeze) style=Breeze icons=breeze colors=BreezeLight accent=#3daee9 ;;
    breezedark) style=Breeze icons=breeze-dark colors=BreezeDark accent=#3daee9 ;;
    esac
    set_ kdeglobals KDE widgetStyle $style
    set_ kdeglobals KDE unionStyle tokamak
    set_ kdeglobals Icons Theme $icons
    set_ kwinrc org.kde.kdecoration2 library org.kde.${style,,}
    set_ kwinrc Plugins morphEnabled true
    set_ kwinrc org.kde.kdecoration2 ButtonsOnLeft M
    set_ kwinrc org.kde.kdecoration2 ButtonsOnRight IAX
    aside plasma-apply-colorscheme $colors
    aside plasma-apply-colorscheme -a $accent
    echo "$1" >"$dir/look"
}
case ${1:-} in
start)
    "$0" stop
    mkdir -p "$dir/kwin" "$dir/config"
    [ -s "$dir/look" ] || look light
    cat >"$dir/session.sh" <<S
#!/bin/bash
echo "\$DBUS_SESSION_BUS_ADDRESS" >"$dir/bus"
export KWIN_WAYLAND_NO_PERMISSION_CHECKS=1 KWIN_SCREENSHOT_NO_PERMISSION_CHECKS=1 XDG_CONFIG_HOME="$dir/config" XDG_CACHE_HOME="$dir/kwin"
# What the style asks to know that this is Plasma: the title bar is blurred only there.
export XDG_CURRENT_DESKTOP=KDE XDG_SESSION_DESKTOP=KDE KDE_SESSION_VERSION=6 KDE_FULL_SESSION=true
unset DISPLAY WAYLAND_DISPLAY
exec "$tokamak" kwin_wayland --virtual --output-count ${OUTPUTS:-1} --width ${2:-1440} --height ${3:-920} --scale ${4:-1} --no-lockscreen --no-global-shortcuts --socket office-$name
S
    chmod +x "$dir/session.sh"
    rm -f "$dir/bus"
    systemd-run --user --quiet --collect --unit="$unit" -p MemoryMax=5G -p MemorySwapMax=1G env -u XDG_SESSION_TYPE dbus-run-session "$dir/session.sh"
    for _ in $(seq 60); do [ -S "$XDG_RUNTIME_DIR/office-$name" ] && break; sleep 0.1; done
    pictures=images; [[ $(cat "$dir/look") == *dark ]] && pictures=images_dark
    inside setsid qml "$here/tools/wallpaper.qml" -- "${WALLPAPER:-$HOME/kde/work/materials/prefix/share/wallpapers/Next/contents/$pictures/5120x2880.png}" >"$dir/wallpaper.log" 2>&1 & disown
    WAYLAND_DISPLAY=office-$name setsid "$fake" hold >/dev/null 2>&1 & disown
    ;;
look) look "$2" ;;
stop) systemctl --user stop "$unit" 2>/dev/null; rm -f "$XDG_RUNTIME_DIR/office-$name" "$XDG_RUNTIME_DIR/office-$name.lock" ;;
run)
    shift
    [ -s "$dir/pid" ] && kill "$(cat "$dir/pid")" 2>/dev/null && sleep 0.4
    inside setsid systemd-run --user --quiet --scope -p MemoryMax=4G -p MemorySwapMax=0 "${BUILD:-$here/build}/bin/tokamak-office" "$@" >"$dir/log" 2>&1 &
    for _ in $(seq 50); do pid=$(pgrep -n -f "^${BUILD:-$here/build}/bin/tokamak-office( |$)") && break; sleep 0.1; done
    echo "$pid" >"$dir/pid"
    ;;
do) shift; WAYLAND_DISPLAY=office-$name "$fake" "$@" ;;
shot) inside python3 "$HOME/kde/tools/krec.py" --shot "$2" ;;
log) tail -n "${2:-40}" "$dir/log" ;;
env) shift; inside "$@" ;;
*) sed -n 5,15p "$0" ;;
esac
