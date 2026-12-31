#!/bin/bash
# SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
# SPDX-License-Identifier: GPL-2.0-or-later
#
# Builds, starts the application on the stage and takes a picture of it: try.sh PICTURE.png [ARGUMENTS…]
here=$(dirname "$(readlink -f "$0")")
"$here/build.sh" || exit 1
"$here/stage.sh" run "${@:2}"
sleep "${WAIT:-5}"
"$here/stage.sh" log 30 | cut -c1-400
"$here/stage.sh" shot "$1"
