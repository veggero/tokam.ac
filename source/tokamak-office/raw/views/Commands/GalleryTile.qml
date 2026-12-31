// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import org.kde.kirigami as Kirigami

// One thing to pick from a gallery: its picture over its name.
ToolButton {
    id: tile

    property var entry: ({})
    property Component picture
    property bool current: false
    // Where the keyboard is.
    property bool focused: false
    readonly property bool playing: tile.hovered || tile.focused

    focusPolicy: Qt.NoFocus
    text: tile.entry.text ?? ""
    checkable: tile.current
    checked: tile.current
    down: pressed || tile.focused
    implicitHeight: contentItem.implicitHeight + tile.topPadding + tile.bottomPadding
    // A click unchecks what can be checked.
    onClicked: checked = Qt.binding(() => tile.current)

    contentItem: Column {
        spacing: Kirigami.Units.smallSpacing / 2
        Loader {
            readonly property var entry: tile.entry
            readonly property bool playing: tile.playing
            sourceComponent: tile.picture
            anchors.horizontalCenter: parent.horizontalCenter
        }
        Label {
            width: parent.width
            text: tile.text
            font: Kirigami.Theme.smallFont
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
            wrapMode: Text.Wrap
            maximumLineCount: 2
            ToolTip.text: tile.text
            ToolTip.visible: tile.hovered && truncated
            ToolTip.delay: Kirigami.Units.toolTipDelay
        }
    }
}
