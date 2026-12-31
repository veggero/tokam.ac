// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import org.kde.kirigami as Kirigami

// Breeze's keyboard-focus mark for a custom control, drawn over it: a
// one-pixel outline in the focus colour that fades in while `shown`. Put it
// inside the control, filling it; `inset` grows it outwards past the edge.
// The usual `shown` is the control's activeFocus while
// Office.ModifierWatcher.keyboardNavigating: the keyboard moved it there.
//
// The outline is only built while shown, as delegates that are made again
// and again (clips, rows, tiles) would otherwise each carry one.
Item {
    id: frame

    property bool shown: false
    property real inset: 0
    property real radius: Kirigami.Units.cornerRadius
    // Over the focus colour, for a mark drawn inside a highlighted fill.
    property color color: "transparent"

    anchors.fill: parent
    anchors.margins: -frame.inset

    Loader {
        anchors.fill: parent
        active: frame.shown
        sourceComponent: Rectangle {
            radius: frame.radius
            color: "transparent"
            border.width: 1
            border.color: frame.color.a > 0 ? frame.color : Kirigami.Theme.focusColor
            NumberAnimation on opacity { from: 0; to: 1; duration: Kirigami.Units.shortDuration }
        }
    }
}
