// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import org.kde.kirigami as Kirigami
import Office as Office

// A transition in a gallery: a small preview of it, or an empty slide for none.
Item {
    id: picture

    property var transition: null
    property bool playing: false
    implicitWidth: Kirigami.Units.gridUnit * 4
    implicitHeight: Math.round(picture.width * 9 / 16)

    Office.TransitionPreview {
        anchors.fill: parent
        visible: !!picture.transition
        transition: picture.transition ?? ({})
        playing: picture.playing && visible
        // Half way through these there is little but black.
        still: ({ "cut-through-black": 0.75, "zoom-rotate-in": 0.88, honeycomb: 0.15, vortex: 0.3, "turn-around": 0.3 })[picture.transition?.id] ?? 0.45
    }
    Rectangle {
        anchors.fill: parent
        visible: !picture.transition
        color: Kirigami.Theme.backgroundColor
        border.color: Qt.alpha(Kirigami.Theme.textColor, 0.25)
        Rectangle {
            anchors.centerIn: parent
            width: Math.sqrt(parent.width * parent.width + parent.height * parent.height) - 2
            height: 1
            rotation: -Math.atan2(parent.height, parent.width) * 180 / Math.PI
            color: Qt.alpha(Kirigami.Theme.textColor, 0.35)
            antialiasing: true
        }
    }
}
