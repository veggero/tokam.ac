// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick

// Keeps a checkable button's tick on `on`, a state kept elsewhere (a node's setting, an app
// setting, a pick under way). A click ticks the button itself, and a `checked: on` binding
// only puts that right when `on` changes: not when the change asked for is refused or comes
// later, nor after an undo back to what it read before. So the tick goes back on `on` as
// soon as the user moves it, and `asked` says what they asked for; a Switch dragged back
// to where it was asks nothing (its `clicked` is sent all the same).
QtObject {
    id: follow

    required property QtObject button
    property bool on: false

    signal asked(bool wanted)

    readonly property Connections watch: Connections {
        target: follow.button
        function onCheckedChanged() {
            const wanted = follow.button.checked
            if (wanted === follow.on) return
            follow.button.checked = Qt.binding(() => follow.on)
            follow.asked(wanted)
        }
    }

    Component.onCompleted: follow.button.checked = Qt.binding(() => follow.on)
}
