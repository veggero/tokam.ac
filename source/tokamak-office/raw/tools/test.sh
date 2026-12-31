#!/bin/bash
# SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
# SPDX-License-Identifier: GPL-2.0-or-later
#
# Builds, then runs the tests, two at a time: test.sh [-R NAME]
here=$(dirname "$(dirname "$(readlink -f "$0")")")
"$here/tools/build.sh" || exit 1
systemd-run --user --quiet --scope -p MemoryMax=5G -p MemorySwapMax=0 "$here/tools/tokamak.sh" ctest --test-dir "${BUILD:-$here/build}" --output-on-failure -j2 "$@" 2>&1 | grep -v "^Internal ctest\|^Test project\|Start " | cut -c1-300 | tail -40
