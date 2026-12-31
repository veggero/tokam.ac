// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import org.kde.kirigami as Kirigami
import Office as Office

// The commands of a tab, in one row. What does not fit goes, from the end, in
// the popover of a button after the last that does. Children are the commands
// themselves, with a CommandSeparator between groups.
Item {
    id: root

    default property alias commands: held.data
    implicitHeight: Office.SettingStyle.fieldHeight
    clip: true

    // Where things are before they are placed, and between: out of sight, but not
    // hidden, or a row of them would say it is as wide as nothing.
    Item { id: held; y: -10000; enabled: false }

    property var order: []
    Component.onCompleted: {
        // A Repeater's rows come after it, as they are made.
        root.order = Array.from(held.children)
        root.place()
    }
    onWidthChanged: placing.restart()
    Timer { id: placing; interval: 0; onTriggered: root.place() }

    function place() {
        if (!root.order.length || root.width <= 0) return
        const gap = Kirigami.Units.smallSpacing / 2
        const items = root.order.filter(i => !(i instanceof Repeater) && i.shown !== false)
        const widthOf = i => Math.ceil(i.implicitWidth || i.width)
        const total = items.reduce((sum, i) => sum + widthOf(i) + gap, 0)
        const room = total <= root.width ? root.width : root.width - more.width - gap
        let x = 0, left = []
        for (const item of items) {
            if (left.length || x + widthOf(item) > room) {
                left.push(item)
                continue
            }
            item.parent = row
            item.x = x
            item.height = item.separates || !item.implicitHeight ? row.height : Math.min(item.implicitHeight, row.height)
            item.y = Math.round((row.height - item.height) / 2)
            item.visible = true
            x += widthOf(item) + gap
        }
        // A separator with nothing after it separates nothing.
        for (const item of root.order.filter(i => i.shown === false)) item.parent = held
        while (left.length && left[0].separates) left.shift().parent = held
        more.x = x
        more.visible = left.length > 0
        for (const item of left) {
            item.parent = item.separates ? held : overflow
            if (!item.separates) item.height = Math.min(item.implicitHeight || row.height, row.height)
        }
    }

    Item { id: row; anchors.fill: parent }

    Office.TipToolButton {
        id: more
        visible: false
        height: parent.height
        icon.name: "overflow-menu"
        text: i18n("More commands")
        display: AbstractButton.IconOnly
        focusPolicy: Qt.TabFocus
        down: pressed || popover.visible
        onClicked: popover.visible ? popover.close() : popover.open()
        Office.Popover {
            id: popover
            y: more.height
            x: more.width - width
            padding: Kirigami.Units.smallSpacing * 2
            Flow {
                id: overflow
                spacing: Kirigami.Units.smallSpacing
                width: Kirigami.Units.gridUnit * 18
            }
        }
    }

    // A command that shows or hides, or whose words arrive, moves the others.
    Repeater {
        model: root.order.length
        Item {
            required property int index
            readonly property Item watched: root.order[index]
            readonly property real theirs: watched ? watched.implicitWidth : 0
            readonly property bool theirShown: watched ? watched.shown !== false : false
            onTheirsChanged: placing.restart()
            onTheirShownChanged: placing.restart()
        }
    }
}
