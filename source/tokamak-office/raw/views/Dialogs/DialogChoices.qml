// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import org.kde.kirigami as Kirigami
import Office as Office

// The commands of a popup such as a filter's, or what a cell can have in it: LibreOffice makes them lists, here they are as in a menu.
ListView {
    id: root

    required property Office.DialogControl control
    readonly property bool fills: true
    // The command another popup has been opened by.
    property Item opener: null
    function run() {
        root.opener = currentItem
        root.control.activate(currentIndex)
    }

    implicitWidth: Math.max(Kirigami.Units.gridUnit * 10, Math.ceil(fine.advanceWidth(root.model.widest[0] ?? "")) + Kirigami.Units.iconSizes.small + Kirigami.Units.gridUnit * 2)
    implicitHeight: Math.min(contentHeight, Kirigami.Units.gridUnit * 18)
    interactive: contentHeight > height
    boundsBehavior: Flickable.StopAtBounds
    clip: interactive
    ScrollBar.vertical: ScrollBar {}
    Kirigami.WheelHandler { target: root }
    activeFocusOnTab: true
    model: root.control.rows
    currentIndex: -1
    Accessible.role: Accessible.PopupMenu
    Accessible.name: root.control.label
    FontMetrics { id: fine; font: Kirigami.Theme.defaultFont }

    onActiveFocusChanged: if (activeFocus && currentIndex < 0) model.current < 0 ? root.go(1) : currentIndex = model.current
    function go(by) {
        for (let i = 0, at = currentIndex < 0 && by < 0 ? 0 : currentIndex; i < count; ++i) {
            at = (at + by + count) % count
            if (itemAtIndex(at)?.enabled !== false) return currentIndex = at
        }
    }
    Keys.onDownPressed: root.go(1)
    Keys.onUpPressed: root.go(-1)
    Keys.onPressed: (event) => {
        if (/[^\s\x00-\x1f\x7f]/.test(event.text) && !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier))) {
            const found = root.model.find(event.text, currentIndex + 1)
            if (found >= 0) currentIndex = found
            return event.accepted = true
        }
        if (![Qt.Key_Return, Qt.Key_Enter, Qt.Key_Space, Qt.Key_Right].includes(event.key) || (event.key === Qt.Key_Right && !currentItem?.opens)) return
        event.accepted = true
        root.run()
    }
    // What it stays on opens, or closes what another has opened.
    Timer { id: stay; interval: 200; onTriggered: { root.control.choose(root.currentIndex); if (root.currentItem.opens) root.run() } }

    delegate: ItemDelegate {
        id: row
        required property int index
        required text
        required property var columns
        required property bool separator
        required property bool usable
        readonly property bool opens: columns.length > 1
        width: root.width
        height: separator ? line.implicitHeight : implicitHeight
        enabled: usable && !separator
        focusPolicy: Qt.NoFocus
        property bool open: false
        highlighted: open || (root.currentIndex === index && (hovered || root.activeFocus))
        Accessible.role: Accessible.MenuItem
        onHoveredChanged: if (hovered) { root.currentIndex = index; stay.restart() } else stay.stop()
        onClicked: { root.currentIndex = index; root.run() }
        background.visible: !separator
        contentItem: Item {
            implicitHeight: name.implicitHeight
            Label {
                id: name
                visible: !row.separator
                anchors { left: parent.left; right: more.left }
                text: row.text.replace("...", "…")
                color: row.highlighted ? Kirigami.Theme.highlightedTextColor : Kirigami.Theme.textColor
                elide: Text.ElideRight
            }
            Kirigami.Icon {
                id: more
                visible: row.opens
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                width: Kirigami.Units.iconSizes.small
                height: width
                source: "arrow-right"
                color: name.color
                isMask: true
            }
        }
        MenuSeparator { id: line; visible: row.separator; width: parent.width }
    }
}
