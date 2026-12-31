// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import org.kde.kirigami as Kirigami
import Office as Office

// Pictures of a dialog to pick one from.
Office.DialogWell {
    id: root

    required property Office.DialogControl control
    readonly property Office.DialogRows rows: root.control.rows
    readonly property bool written: root.control.values.textWithIconEnabled !== false
    property size picture: Qt.size(Kirigami.Units.iconSizes.medium, Kirigami.Units.iconSizes.medium)
    readonly property real cellWidth: Math.max(root.picture.width, root.written ? Math.min(widest.advanceWidth, Kirigami.Units.gridUnit * 6) : 0) + sample.leftPadding + sample.rightPadding + Kirigami.Units.smallSpacing
    readonly property real cellHeight: root.picture.height + sample.topPadding + sample.bottomPadding + Kirigami.Units.smallSpacing * 2 + (root.written && widest.text !== "" ? Kirigami.Units.gridUnit * 1.2 : 0)

    implicitWidth: Math.min(Math.max(1, root.rows.count), root.cellWidth > Kirigami.Units.gridUnit * 6 ? 4 : 6) * root.cellWidth + leftPadding + rightPadding + ScrollBar.vertical.implicitWidth
    implicitHeight: Math.min(Math.max(1, Math.ceil(root.rows.count / Math.max(1, Math.floor(implicitWidth / root.cellWidth)))), 4) * root.cellHeight + topPadding + bottomPadding

    GridView {
        id: grid
        activeFocusOnTab: true
        clip: true
        model: root.rows
        cellWidth: root.cellWidth
        cellHeight: root.cellHeight
        currentIndex: root.rows.current
        highlightMoveDuration: 0
        boundsBehavior: Flickable.StopAtBounds
        keyNavigationEnabled: false
        Accessible.role: Accessible.List
        Accessible.name: root.control.label
        onActiveFocusChanged: if (activeFocus) root.control.focused()
        Keys.onPressed: (event) => {
            const across = Math.max(1, Math.floor(width / cellWidth))
            const step = { [Qt.Key_Left]: -1, [Qt.Key_Right]: 1, [Qt.Key_Up]: -across, [Qt.Key_Down]: across }[event.key]
            if (step) root.control.choose(Math.max(0, Math.min(count - 1, currentIndex + step)))
            else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) root.control.activate(currentIndex)
            else return
            event.accepted = true
        }
        delegate: ItemDelegate {
            id: entry
            required property int index
            required text
            required property string picture
            required property string tip
            required property bool selected
            width: root.cellWidth
            height: root.cellHeight
            highlighted: selected
            focusPolicy: Qt.NoFocus
            Accessible.name: text || tip
            Component.onCompleted: if (picture === "") root.control.draw(index, Screen.devicePixelRatio)
            onClicked: {
                grid.forceActiveFocus(Qt.MouseFocusReason)
                root.control.choose(index)
                if (root.control.values.singleclickactivate === true) root.control.activate(index)
            }
            onDoubleClicked: root.control.activate(index)
            ToolTip.text: tip || text
            ToolTip.visible: hovered && ToolTip.text !== ""
            ToolTip.delay: Kirigami.Units.toolTipDelay
            contentItem: Item { Column {
                anchors.centerIn: parent
                width: parent.width
                spacing: Kirigami.Units.smallSpacing
                Image {
                    anchors.horizontalCenter: parent.horizontalCenter
                    source: entry.picture
                    onStatusChanged: if (status === Image.Ready && implicitHeight > 1) root.picture = Qt.size(Math.max(root.picture.width, implicitWidth), Math.max(root.picture.height, implicitHeight))
                }
                Label {
                    visible: root.written && text !== ""
                    width: parent.width
                    text: entry.text
                    font: Kirigami.Theme.smallFont
                    elide: Text.ElideRight
                    horizontalAlignment: Text.AlignHCenter
                    color: entry.highlighted ? Kirigami.Theme.highlightedTextColor : Kirigami.Theme.textColor
                }
            } }
        }
    }
    // How far in what is on an entry is.
    ItemDelegate { id: sample; visible: false; text: "X" }
    TextMetrics { id: widest; font: Kirigami.Theme.smallFont; text: root.rows.widest[0] ?? "" }
}
