#!/bin/bash
# SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
# SPDX-License-Identifier: GPL-2.0-or-later
#
# Compiles into build/ (or $BUILD), printing only what went wrong.
here=$(dirname "$(dirname "$(readlink -f "$0")")")
build=${BUILD:-$here/build}
heavy=
$heavy "$here/tools/tokamak.sh" bash -c "cmake -S '$here' -B '$build' -G Ninja -DCMAKE_CXX_COMPILER_LAUNCHER=ccache >'$build.log' 2>&1 && ninja -C '$build' -j8 >>'$build.log' 2>&1"
status=$?
[ $status = 0 ] || grep -E -A3 "error:|Error|undefined reference|CMake Error" "$build.log" | grep -v "^\[\|^ccache" | awk '!seen[$0]++' | cut -c1-250 | head -${LINES_SHOWN:-30}
grep -E "warning:|Warning:" "$build.log" | sort -u | cut -c1-300 | head -8
exit $status
