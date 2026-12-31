// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick

// A flag up for a moment: from pulse(), or while `held`, until `interval` after.
Timer {
    id: moment
    property bool up: false
    property bool held: false
    onHeldChanged: moment.held ? moment.pulse() : moment.restart()
    function pulse() {
        moment.up = true
        if (moment.held) moment.stop()
        else moment.restart()
    }
    onTriggered: moment.up = false
}
