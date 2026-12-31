// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import Office as Office

// Under the header's "Find a command" field: every command there is for the
// document, narrowed as one types. The field keeps the keys: the arrows move,
// Enter runs, Escape goes back to the document.
Popup {
    id: root

    required property DocumentActions actions
    property Item field: null
    property var page: null

    function openFor(field, page) {
        root.page = page
        root.field = field
        root.parent = field
        field.text = ""
        field.Keys.forwardTo = [keys]
        root.look()
        finder.look(page.document, Object.keys(page.editor.own).concat("RunMacro"))
        root.open()
    }
    function look() {
        list.model = finder.find(root.field?.text ?? "")
        list.currentIndex = 0
        list.positionViewAtBeginning()
    }
    function run(entry) {
        if (!entry || entry.enabled === false) return
        finder.ran(entry.id)
        root.close()
        const action = root.actions.all.find(a => root.idOf(a) === entry.id)
        if (action) action.trigger()
        else root.page.editor.run(entry.id)
    }
    function idOf(action) { return "app:" + (action.key || action.icon.name) }

    Office.CommandFinder {
        id: finder
        kind: root.page?.document.kind ?? Office.OfficeDocument.None
        own: root.actions.all.filter(a => a.enabled).map(a => ({ id: root.idOf(a), name: a.fullName, keywords: a.keywords, icon: a.icon.name,
                                                                 key: a.key ? Office.Keymap.hint(a.key) : "" }))
        onChanged: if (root.visible) root.look()
    }
    Connections {
        target: root.visible ? root.field : null
        function onTextChanged() { root.look() }
        // A popup with a window of its own takes the keyboard, and hands the keys back.
        function onActiveFocusChanged() { if (!root.field.activeFocus && root.popupType !== Popup.Window) root.close() }
    }

    x: parent ? parent.width - width : 0
    y: parent ? parent.height + Kirigami.Units.smallSpacing : 0
    width: Math.max(parent?.width ?? 0, Kirigami.Units.gridUnit * 26)
    height: Math.min(Kirigami.Units.gridUnit * 24, list.contentHeight + topPadding + bottomPadding + (list.count === 0 ? Kirigami.Units.gridUnit * 7 : 0))
    margins: Kirigami.Units.smallSpacing
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutsideParent
    // Not before: closing gives the focus back to the field.
    onClosed: {
        root.field.text = ""
        root.page.editor.header.finding = false
        root.page.focusDocument()
    }

    Item {
        id: keys
        Keys.onPressed: (event) => {
            if (!root.visible) return
            event.accepted = true
            switch (event.key) {
            case Qt.Key_Down: return list.incrementCurrentIndex()
            case Qt.Key_Up: return list.decrementCurrentIndex()
            case Qt.Key_PageDown: list.currentIndex = Math.min(list.count - 1, list.currentIndex + 10); return
            case Qt.Key_PageUp: list.currentIndex = Math.max(0, list.currentIndex - 10); return
            case Qt.Key_Return: case Qt.Key_Enter: return root.run(list.model[list.currentIndex])
            case Qt.Key_Escape: case Qt.Key_Tab: case Qt.Key_Backtab: return root.close()
            }
            event.accepted = false
        }
    }

    contentItem: ListView {
        id: list
        objectName: "foundCommands"
        clip: true
        highlightMoveDuration: 0
        boundsBehavior: Flickable.StopAtBounds
        reuseItems: true
        ScrollBar.vertical: ScrollBar {}
        Kirigami.WheelHandler { target: list }

        delegate: ItemDelegate {
            id: row
            required property var modelData
            required property int index
            readonly property bool own: modelData.id.startsWith("app:")
            objectName: "foundCommand"
            width: ListView.view.width
            highlighted: ListView.isCurrentItem
            focusPolicy: Qt.NoFocus
            enabled: row.own || (row.modelData.enabled && status.enabled)
            onClicked: root.run(row.modelData)
            Office.OfficeCommand {
                id: status
                document: row.own ? null : root.page?.document ?? null
                name: row.own ? "" : row.modelData.id
            }
            Accessible.name: row.modelData.name
            contentItem: RowLayout {
                spacing: Kirigami.Units.largeSpacing
                opacity: row.enabled ? 1 : 0.5
                Kirigami.Icon {
                    source: row.own ? row.modelData.icon : Office.CommandIcons.of(row.modelData.id)
                    Layout.preferredWidth: Kirigami.Units.iconSizes.small
                    Layout.preferredHeight: Kirigami.Units.iconSizes.small
                }
                Label {
                    Layout.fillWidth: true
                    text: row.modelData.name.replace(/<[^>]*>/g, "")
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                }
                Kirigami.Icon {
                    visible: !!row.modelData.recent
                    source: "document-open-recent"
                    opacity: 0.6
                    Layout.preferredWidth: Kirigami.Units.iconSizes.small
                    Layout.preferredHeight: Kirigami.Units.iconSizes.small
                }
                Kirigami.Icon {
                    visible: status.checked
                    source: "checkmark"
                    Layout.preferredWidth: Kirigami.Units.iconSizes.small
                    Layout.preferredHeight: Kirigami.Units.iconSizes.small
                }
                Label {
                    visible: text !== ""
                    text: row.modelData.key
                    opacity: 0.7
                }
            }
        }

        Kirigami.PlaceholderMessage {
            anchors.centerIn: parent
            width: parent.width - Kirigami.Units.gridUnit * 2
            visible: list.count === 0
            text: i18n("Nothing matches “%1”", root.field?.text.trim() ?? "")
        }
    }
}
