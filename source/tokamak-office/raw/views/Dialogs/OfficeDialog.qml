// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import Office as Office

// One of LibreOffice's dialogs as a window of ours: its pages in a list at the side when there are many, as a
// settings window has them, what is on the page, and its answers at the bottom.
ApplicationWindow {
    id: root

    required property Office.DialogWindow dialog
    readonly property Office.DialogControl pages: root.dialog.pages
    readonly property bool sided: root.pages !== null && (root.pages.values.tabs?.length ?? 0) > 5
    readonly property bool tabbed: root.pages !== null && !root.sided && (root.pages.values.tabs?.length ?? 0) > 1
    readonly property real edge: Office.SettingStyle.dialogEdge
    readonly property real top: Office.SettingStyle.startsNamed(root.pages ? root.pages.children[root.pages.page] : root.dialog.content) ? Office.SettingStyle.dialogNameEdge : root.edge
    readonly property size room: Qt.size(Screen.desktopAvailableWidth > 0 ? Screen.desktopAvailableWidth * 0.92 : 1200, Screen.desktopAvailableHeight > 0 ? Screen.desktopAvailableHeight * 0.88 : 800)
    // What it would need for everything in it to be in sight; with many pages, about what the largest of them need, or it would grow from one to the next.
    readonly property size wanted: Qt.size(Math.min(root.room.width, Math.max(page.implicitWidth + root.edge * 2 + (root.sided ? side.width + 1 : 0), footer.implicitWidth + root.edge * 2, tabs.visible ? tabs.implicitWidth : 0, Kirigami.Units.gridUnit * (root.sided ? 40 : 18))),
        Math.min(root.room.height, Math.max(root.sided ? Math.max(Kirigami.Units.gridUnit * 23, Math.min(side.contentHeight, Kirigami.Units.gridUnit * 36)) : 0, page.implicitHeight + root.top + root.edge) + footer.height + (tabs.visible ? tabs.height : 0)))
    property bool grown: false
    property bool renewed: false

    title: root.dialog.title
    flags: Qt.Dialog
    modality: root.dialog.modal ? Qt.WindowModal : Qt.NonModal
    color: Kirigami.Theme.backgroundColor
    minimumWidth: Math.min(Kirigami.Units.gridUnit * 16, root.wanted.width)
    minimumHeight: Math.min(Kirigami.Units.gridUnit * 8, root.wanted.height)
    // It grows with a page that needs more, and stays as large as it was made by hand, or by the step before.
    onWantedChanged: if (root.visible) Qt.callLater(root.fit)
    function fit() {
        const stepped = root.dialog.buttons.some(b => b.name === "next")
        const again = root.dialog.collapsed || !root.grown || (root.renewed && !stepped && (root.wanted.width < root.width * 0.7 || root.wanted.height < root.height * 0.7))
        root.renewed = false
        root.asked = Qt.size(again ? root.wanted.width : Math.max(root.width, root.wanted.width), again ? root.wanted.height : Math.max(root.height, root.wanted.height))
        root.ask()
        settled.restart()
    }
    property size asked
    // Both at once: one after the other, the second puts the first back.
    function ask() { if (root.width !== root.asked.width || root.height !== root.asked.height) root.setGeometry(root.x, root.y, root.asked.width, root.asked.height) }
    // KWin may still be answering for the size before, and put that back.
    Timer { id: settled; interval: 500 }
    onWidthChanged: if (settled.running) Qt.callLater(root.ask)
    onHeightChanged: if (settled.running) Qt.callLater(root.ask)
    Connections {
        target: root.dialog
        // Its buttons stay under the pointer while what it says is much the same, as from one misspelled word to the next.
        function onContentChanged() { root.renewed = true; Qt.callLater(root.fit) }
    }
    Component.onCompleted: {
        root.dialog.shownBy = root
        root.width = root.wanted.width
        root.height = root.wanted.height
        root.visible = true
        root.grown = true
        root.fit()
        root.startTyping()
    }
    onClosing: (close) => { close.accepted = false; root.dialog.close() }

    // The cursor goes where LibreOffice wants it, or into the first thing there is.
    function startTyping() {
        const first = root.dialog.startsAt()
        if (first?.item && first.type !== "pushbutton") return first.item.takeFocus()
        const next = page.nextItemInFocusChain()
        next?.forceActiveFocus(Qt.TabFocusReason)
    }

    Item {
        id: keys
        anchors.fill: parent
        focus: true
        // Enter goes to a button the cursor is on, as elsewhere in Plasma, or else to the one that answers.
        Keys.onPressed: (event) => {
            if (event.key === Qt.Key_Escape) root.dialog.close()
            else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                const on = root.activeFocusItem
                if (on instanceof Button && !on.checkable) on.clicked()
                else root.dialog.accept()
            } else if (event.modifiers === Qt.ControlModifier && (event.key === Qt.Key_PageDown || event.key === Qt.Key_PageUp) && root.pages) {
                const count = root.pages.values.tabs.length
                root.pages.showPage((root.pages.page + (event.key === Qt.Key_PageDown ? 1 : count - 1)) % count)
            } else return
            event.accepted = true
        }

        Loader {
            id: tabs
            active: root.tabbed
            visible: active
            anchors { left: parent.left; right: parent.right; top: parent.top }
            sourceComponent: Office.DialogTabBar { pages: root.pages }
        }

        Item {
            visible: root.sided
            anchors { left: parent.left; top: parent.top; bottom: footer.top }
            width: side.width
            ListView {
                id: side
                width: Math.min(Math.ceil(longest.advanceWidth) + Kirigami.Units.gridUnit * 3, Kirigami.Units.gridUnit * 14)
                height: parent.height
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                activeFocusOnTab: root.sided
                keyNavigationEnabled: false
                model: root.sided ? root.pages.values.tabs : []
                currentIndex: root.pages?.page ?? 0
                ScrollBar.vertical: ScrollBar {}
                Kirigami.WheelHandler { target: side }
                Accessible.role: Accessible.PageTabList
                TextMetrics { id: longest; font: Kirigami.Theme.defaultFont; text: root.sided ? root.pages.values.tabs.reduce((a, t) => t.text.length > a.length ? t.text : a, "") : "" }
                Keys.onUpPressed: root.pages.showPage(Math.max(0, root.pages.page - 1))
                Keys.onDownPressed: root.pages.showPage(Math.min(count - 1, root.pages.page + 1))
                delegate: ItemDelegate {
                    id: tab
                    required property var modelData
                    required property int index
                    width: ListView.view.width
                    text: modelData.text.replace("~", "")
                    highlighted: index === side.currentIndex
                    focusPolicy: Qt.NoFocus
                    Accessible.role: Accessible.PageTab
                    onClicked: { side.forceActiveFocus(Qt.MouseFocusReason); root.pages.showPage(index) }
                }
            }
            Kirigami.Separator { anchors { left: parent.right; top: parent.top; bottom: parent.bottom } }
        }

        Flickable {
            id: scroll
            anchors { left: parent.left; right: parent.right; top: tabs.visible ? tabs.bottom : parent.top; bottom: footer.top; leftMargin: root.sided ? side.width + 1 : 0 }
            contentWidth: Math.max(width, page.implicitWidth + root.edge * 2)
            contentHeight: Math.max(height, page.implicitHeight + root.top + root.edge)
            boundsBehavior: Flickable.StopAtBounds
            interactive: contentHeight > height + 1 || contentWidth > width + 1
            clip: true
            ScrollBar.vertical: ScrollBar {}
            ScrollBar.horizontal: ScrollBar {}
            Kirigami.WheelHandler { target: scroll }
            // What the cursor goes into by Tab comes into sight.
            readonly property Item at: root.activeFocusItem
            onAtChanged: {
                let up = at
                while (up && up !== page) up = up.parent
                if (!up) return
                const top = at.mapToItem(page, 0, 0).y, bottom = top + at.height
                if (at.height > height) return
                if (top + root.edge < contentY + root.edge) contentY = Math.max(0, top)
                else if (bottom + root.edge * 2 > contentY + height) contentY = Math.min(contentHeight - height, bottom + root.edge * 2 - height)
            }
            Loader {
                id: page
                x: root.edge
                y: root.top
                width: scroll.contentWidth - root.edge * 2
                height: root.dialog.content.growsDown ? scroll.contentHeight - root.top - root.edge : implicitHeight
                focus: true
                sourceComponent: root.pages ? paged : whole
                Component { id: whole; Office.DialogBox { control: root.dialog.content } }
                Component { id: paged; Office.DialogTabs { control: root.pages; barShown: false } }
            }
        }

        Office.DialogAnswers {
            id: footer
            dialog: root.dialog
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        }
    }
}
