// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import org.kde.kirigami as Kirigami
import Office as Office

// A part of a dialog LibreOffice draws itself: a preview, the borders of a cell, a dial. The pointer and the
// keys go to it, the places as parts of its size.
Item {
    id: root

    required property Office.DialogControl control
    // What only shows how it will look lies in a frame, or on a paper if it is drawn on one, as wide as there is room for.
    readonly property bool preview: root.control.preview
    // The sentence a word of is not in the dictionary, other text to change, and the characters to pick one of, lie on one too.
    readonly property bool paper: root.preview || root.control.name === "errorsentence" || /^textview|charset$/.test(root.control.name)
    readonly property real inset: root.paper ? Kirigami.Units.smallSpacing : 0

    // LibreOffice draws no edge around a text, and nothing at all of an empty one before it is clicked.
    readonly property bool writes: root.control.name.startsWith("textview")
    readonly property bool blank: root.writes && root.control.picture === ""

    implicitWidth: (root.blank ? Kirigami.Units.gridUnit * 11 : root.control.pictureSize.width) + root.inset * 2
    implicitHeight: (root.blank ? Kirigami.Units.gridUnit * 14 : root.control.pictureSize.height) + root.inset * 2
    activeFocusOnTab: !root.preview && root.control.enabled
    Accessible.role: Accessible.Graphic
    Accessible.name: root.control.label
    Accessible.description: root.control.tip
    onActiveFocusChanged: if (activeFocus) root.control.focused()
    Keys.onPressed: (event) => event.accepted = ![Qt.Key_Tab, Qt.Key_Backtab, Qt.Key_Escape, Qt.Key_Return, Qt.Key_Enter].includes(event.key) && root.control.key(event.key, event.modifiers, event.text)

    Frame { visible: root.paper && !root.control.onWhite && (root.writes || (!root.control.edged && root.control.picture !== "")); anchors.fill: parent }
    Rectangle {
        visible: root.paper && root.control.onWhite
        anchors.fill: parent
        radius: Kirigami.Units.cornerRadius
        color: "white"
        border.color: Kirigami.ColorUtils.linearInterpolation(Kirigami.Theme.backgroundColor, Kirigami.Theme.textColor, Kirigami.Theme.frameContrast)
    }
    Image {
        id: picture
        source: root.control.picture
        cache: false
        x: root.paper ? Math.round((root.width - width) / 2) : 0
        y: root.paper ? Math.round((root.height - height) / 2) : 0
        width: implicitWidth
        height: implicitHeight
        opacity: root.enabled ? 1 : 0.5
    }
    // LibreOffice takes a press by itself for the second of a double click, so it is told of one only when something is dragged.
    MouseArea {
        id: pointer
        anchors.fill: root.blank ? root : picture
        preventStealing: true
        property point start
        property bool drags: false
        property bool twice: false
        readonly property bool draggable: !/char/.test(root.control.name)
        function tell(what, at) {
            const x = Math.max(0, Math.min(1, at.x / Math.max(1, width))), y = Math.max(0, Math.min(1, at.y / Math.max(1, height)))
            root.control.send(what, x + ";" + y)
        }
        onPressed: (mouse) => {
            if (!root.preview) root.forceActiveFocus(Qt.MouseFocusReason)
            start = Qt.point(mouse.x, mouse.y)
            drags = false
            twice = false
        }
        onPositionChanged: (mouse) => {
            if (!drags && draggable && Math.hypot(mouse.x - start.x, mouse.y - start.y) > 2) {
                drags = true
                tell("mousedown", start)
            }
            if (drags) tell("mousemove", mouse)
        }
        onReleased: (mouse) => { if (!twice) tell(drags ? "mouseup" : "click", mouse) }
        onDoubleClicked: (mouse) => { twice = true; tell("dblclick", mouse) }
    }
    Office.FocusFrame { shown: root.activeFocus && root.activeFocusOnTab; inset: -2 }
}
