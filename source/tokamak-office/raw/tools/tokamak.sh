#!/bin/bash
# SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
# SPDX-License-Identifier: GPL-2.0-or-later
#
#   tokamak.sh CMD…    runs CMD with Tokamak's Qt, frameworks and style where they are built, with the system's elsewhere
#                      NEWER=PREFIX: what is there goes first, such as a fix of the style that isn't shipped yet
kde=$HOME/kde qt=$HOME/Qt/6.12.0/gcc_64
style=$kde/work/materials/prefix
# All of it as it is shipped, icons too: what runs has it in front. Only for reading, the test rigs share its files.
whole=$kde/overlay/tokamak-ready
newer=${NEWER:-$whole}
[ -d "$style" ] && [ -z "${SYSTEM_KDE:-}" ] || exec "$@"
lib=lib/x86_64-linux-gnu
export PATH="$newer/bin:$whole/bin:$style/bin:$kde/usr-master/bin:$qt/bin:$PATH"
export LD_LIBRARY_PATH="$newer/$lib:$whole/$lib:$style/$lib:$kde/usr-master/$lib:$qt/lib"
export QT_PLUGIN_PATH="$newer/$lib/plugins:$whole/$lib/plugins:$style/$lib/plugins:$kde/usr-master/$lib/plugins"
export QML_IMPORT_PATH="$newer/$lib/qml:$whole/$lib/qml:$style/$lib/qml:$kde/usr-master/$lib/qml"
export XDG_DATA_DIRS="$whole/share:$style/share:$kde/usr-master/share:/usr/share"
export CMAKE_PREFIX_PATH="$style:$kde/usr-master:$qt"
exec "$@"
