// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import org.kde.kirigami as Kirigami
import Office as Office

// The choices of a combo box, for however many there are: only the ones in sight are made.
Popup {
    id: root

    required property Office.DialogRows rows
    property int current: -1
    property real least: 0
    signal picked(int index)
    // Kept in words for the list to open as wide as its longest.
    readonly property real longest: widest.advanceWidth + sample.leftPadding + sample.rightPadding + leftPadding + rightPadding + bar.implicitWidth

    function show(index) {
        root.current = index
        list.positionViewAtIndex(Math.max(0, index), ListView.Center)
    }
    function move(by) {
        if (root.rows.count > 0) root.current = Math.max(0, Math.min(root.rows.count - 1, root.current + by))
        list.positionViewAtIndex(root.current, ListView.Contain)
    }

    popupType: Popup.Window
    width: Math.min(Math.max(root.least, root.longest), Kirigami.Units.gridUnit * 30)
    height: Math.min(list.contentHeight, Kirigami.Units.gridUnit * 18) + topPadding + bottomPadding
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutsideParent
    TextMetrics { id: widest; font: Kirigami.Theme.defaultFont; text: root.rows.widest[0] ?? "" }
    // How far in the words of a row are.
    ItemDelegate { id: sample; visible: false; text: "X" }

    contentItem: ListView {
        id: list
        clip: true
        model: root.visible ? root.rows : null
        currentIndex: root.current
        highlightMoveDuration: 0
        boundsBehavior: Flickable.StopAtBounds
        ScrollBar.vertical: ScrollBar { id: bar }
        Kirigami.WheelHandler { target: list }
        onModelChanged: if (model) Qt.callLater(root.show, root.current)
        delegate: ItemDelegate {
            required property int index
            required text
            width: ListView.view.width - (bar.visible ? bar.width : 0)
            highlighted: index === root.current
            Accessible.name: text
            onHoveredChanged: if (hovered) root.current = index
            onClicked: { root.picked(index); root.close() }
        }
    }
}
