// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import org.kde.kirigami as Kirigami

// Tabs in an editor's footer that join its body above them: the ways a document
// is seen, the sheets of a workbook.
//   model: [{ text, icon, tip }]     activated(index): one was picked
// `compact` leaves the icons of the ones not shown.
TabBar {
    id: tabs

    property var model: []
    property int current: -1
    property bool compact: false
    signal activated(int index)

    // The tab shown is one with what is above it, the paper's surroundings unless told: the palette has their colour as a button's.
    Kirigami.Theme.colorSet: Kirigami.Theme.Button
    Kirigami.Theme.inherit: false
    position: TabBar.Footer
    currentIndex: tabs.current
    focusPolicy: Qt.TabFocus
    implicitHeight: Kirigami.Units.gridUnit * 2
    contentHeight: tabs.height

    Repeater {
        model: tabs.model
        TabButton {
            id: tab
            required property int index
            required property var modelData
            readonly property bool iconOnly: tabs.compact && icon.name !== "" && !checked
            text: tab.iconOnly ? "" : modelData.text
            icon.name: modelData.icon ?? ""
            width: tab.iconOnly ? Kirigami.Units.gridUnit * 2.5 : implicitWidth
            height: tabs.height
            Accessible.name: modelData.text
            focusPolicy: Qt.TabFocus
            onClicked: {
                tabs.activated(tab.index)
                tabs.currentIndex = Qt.binding(() => tabs.current)
            }
            ToolTip.text: [tab.iconOnly ? "<b>" + modelData.text + "</b>" : "", modelData.tip ?? ""].filter(line => line !== "").join("<br>")
            ToolTip.visible: hovered && ToolTip.text !== ""
            ToolTip.delay: Kirigami.Units.toolTipDelay
        }
    }
}
