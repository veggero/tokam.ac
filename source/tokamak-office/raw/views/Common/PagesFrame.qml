// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

// A window of pages, as System Settings is one: a field that searches over the
// list of pages at the left, the title and the buttons of the page on show
// over it, both in one header with the title bar.
ColumnLayout {
    id: frame

    // [{ id, text, icon, tip }], those `after` at the foot of the list.
    property var pages: []
    property var after: []
    // The id of the one on show.
    property string current
    property string title
    property alias search: field
    property alias actions: actionRow.data
    default property alias content: body.data
    readonly property real sideWidth: Math.round(Math.min(Kirigami.Units.gridUnit * 14, frame.width * 0.3))
    signal picked(string id)
    // Right from the list: on to the page's own things.
    signal entered()

    spacing: 0

    // The keyboard goes round the parts of the window, as it does over a document.
    Keys.onPressed: (event) => {
        const by = Keymap.matches(event, "view.nextPart") ? 1 : Keymap.matches(event, "view.previousPart") ? -1 : 0
        if (by === 0) return
        const parts = [field, list, body], within = (part, item) => { while (item && item !== part) item = item.parent; return !!item }
        const at = Math.max(0, parts.findIndex(part => within(part, frame.Window.activeFocusItem)))
        const part = parts[(at + by + parts.length) % parts.length], first = part === body ? body.nextItemInFocusChain(true) : part
        if (within(part, first)) first.forceActiveFocus(by > 0 ? Qt.TabFocusReason : Qt.BacktabFocusReason)
        event.accepted = true
    }

    ToolBar {
        id: header
        Layout.fillWidth: true
        contentItem: RowLayout {
            spacing: Kirigami.Units.largeSpacing
            Kirigami.SearchField {
                id: field
                Layout.preferredWidth: frame.sideWidth - header.leftPadding - parent.spacing
                focusSequences: []
                // Return only, not a pause in typing.
                autoAccept: false
                Keys.onDownPressed: list.forceActiveFocus(Qt.TabFocusReason)
            }
            Kirigami.Separator { Layout.fillHeight: true }
            Kirigami.Heading {
                Layout.fillWidth: true
                text: frame.title
                elide: Text.ElideRight
            }
            RowLayout {
                id: actionRow
                spacing: Kirigami.Units.smallSpacing
            }
        }
    }

    RowLayout {
        spacing: 0

        component PageItem: ItemDelegate {
            id: item
            required property var modelData
            required property int index
            text: modelData.text
            icon.name: modelData.icon
            highlighted: frame.current === modelData.id
            onClicked: { list.forceActiveFocus(Qt.MouseFocusReason); frame.picked(modelData.id) }
            ToolTip.text: modelData.tip ?? ""
            ToolTip.visible: hovered && ToolTip.text !== ""
            ToolTip.delay: Kirigami.Units.toolTipDelay
        }
        ColumnLayout {
            Layout.preferredWidth: frame.sideWidth
            Layout.fillWidth: false
            spacing: 0
            ScrollView {
                Layout.fillWidth: true
                Layout.fillHeight: true
                ListView {
                    id: list
                    objectName: "pageList"
                    model: frame.pages
                    clip: true
                    keyNavigationEnabled: true
                    currentIndex: frame.pages.findIndex(p => p.id === frame.current)
                    // The arrows go from one page to the next, as a click does.
                    Keys.onUpPressed: currentIndex > 0 ? frame.picked(frame.pages[currentIndex - 1].id) : field.forceActiveFocus(Qt.BacktabFocusReason)
                    Keys.onDownPressed: if (currentIndex < count - 1) frame.picked(frame.pages[currentIndex + 1].id)
                    Keys.onRightPressed: frame.entered()
                    delegate: PageItem { width: ListView.view.width }
                }
            }
            Repeater {
                model: frame.after
                PageItem {
                    Layout.fillWidth: true
                    // As far from the window's edge below as it is beside.
                    Layout.bottomMargin: index === frame.after.length - 1 ? leftInset - bottomInset : 0
                }
            }
        }
        Kirigami.Separator { Layout.fillHeight: true }
        Item {
            id: body
            Layout.fillWidth: true
            Layout.fillHeight: true
        }
    }
}
