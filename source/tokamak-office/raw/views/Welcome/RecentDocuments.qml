// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import Office as Office

// The recent documents, as cards or as a list, the pinned ones first. The
// home page shows a few of them, the Recent page every one.
ColumnLayout {
    id: root

    // RecentFiles.entries.
    required property var documents
    // What is searched for, or "".
    property string query: ""
    // How many at most, or -1 for all of them.
    property int limit: -1
    // "grid" or "list", and the id of one of `orders`.
    property string mode: "grid"
    property string order: "opened"
    // When the list was last read: the "2 hours ago"s are worked out against it.
    property real now: Date.now()
    // Up from the first of them.
    property var above: () => false

    signal openRequested(url file)
    signal copyRequested(url file, string name)
    signal versionsRequested(url file)

    readonly property var shown: {
        const found = root.documents.filter(d => (d.name + " " + d.folder + " " + Office.FileFormats.typeName(d.kind)).toLowerCase().includes(root.query))
        const before = {
            opened: (a, b) => b.opened - a.opened,
            edited: (a, b) => b.edited - a.edited,
            name: (a, b) => a.name.localeCompare(b.name),
            kind: (a, b) => a.kind - b.kind || b.opened - a.opened,
        }[root.order]
        found.sort((a, b) => b.pinned - a.pinned || before(a, b))
        return root.limit < 0 ? found : found.slice(0, Math.max(root.limit, found.filter(d => d.pinned).length))
    }

    function whenText(ms) {
        const minutes = Math.floor((root.now - ms) / 60000)
        if (ms <= 0) return ""
        if (minutes < 1) return i18n("Just now")
        if (minutes < 60) return i18np("%1 minute ago", "%1 minutes ago", minutes)
        const at = new Date(ms), today = new Date(root.now)
        const days = Math.round((new Date(today.getFullYear(), today.getMonth(), today.getDate()) - new Date(at.getFullYear(), at.getMonth(), at.getDate())) / 86400000)
        const time = at.toLocaleTimeString(Qt.locale(), Locale.ShortFormat)
        if (days <= 0) return i18nc("a document's time, today", "Today %1", time)
        if (days === 1) return i18nc("a document's time, yesterday", "Yesterday %1", time)
        return at.toLocaleDateString(Qt.locale(), Locale.ShortFormat)
    }
    function lineOf(document) {
        return !document.found ? i18n("Not found") : root.whenText(root.order === "edited" ? document.edited : document.opened)
    }
    function focusFirst() { root.mode === "grid" ? cards.focusFirst() : rows.itemAt(0)?.forceActiveFocus(Qt.TabFocusReason) }
    function open(document) {
        if (document.found) return root.openRequested(document.url)
        menu.document = document
        menu.popup()
    }
    function openMenu(document, byPointer, item) {
        menu.document = document
        if (byPointer) menu.popup()
        else menu.popup(item, 0, item.height)
    }

    spacing: Kirigami.Units.smallSpacing

    WelcomeCards {
        id: cards
        Layout.fillWidth: true
        visible: root.mode === "grid"
        above: root.above
        model: root.mode === "grid" ? root.shown : []
        delegate: WelcomeCard {
            id: card
            required property var modelData
            objectName: "recentDocument"
            Layout.fillWidth: true
            name: modelData.name
            line: [root.lineOf(modelData), modelData.folder.split("/").pop()].filter(t => t !== "").join(" · ")
            file: modelData.url
            kind: modelData.kind
            pinned: modelData.pinned
            gone: !modelData.found
            tip: Office.Places.pathOf(modelData.url)
            onClicked: root.open(modelData)
            onMenuRequested: (byPointer) => root.openMenu(modelData, byPointer, card)
            Keys.onDeletePressed: Office.RecentFiles.forget(modelData.url)
        }
    }

    Frame {
        Layout.fillWidth: true
        // The rows have margins at the sides.
        leftPadding: 0
        rightPadding: 0
        visible: root.mode === "list" && root.shown.length > 0
        contentItem: ColumnLayout {
            spacing: 0
            Repeater {
                id: rows
                model: root.mode === "list" ? root.shown : []
                ItemDelegate {
                    id: row
                    required property var modelData
                    required property int index
                    objectName: "recentDocument"
                    Layout.fillWidth: true
                    onClicked: root.open(modelData)
                    Keys.onDownPressed: rows.itemAt(index + 1)?.forceActiveFocus(Qt.TabFocusReason)
                    Keys.onUpPressed: index > 0 ? rows.itemAt(index - 1).forceActiveFocus(Qt.BacktabFocusReason) : root.above()
                    Keys.onReturnPressed: row.clicked()
                    Keys.onMenuPressed: root.openMenu(modelData, false, row)
                    Keys.onDeletePressed: Office.RecentFiles.forget(modelData.url)

                    Accessible.name: row.modelData.name
                    ToolTip.visible: row.hovered
                    ToolTip.text: Office.Places.pathOf(row.modelData.url)
                    ToolTip.delay: Kirigami.Units.toolTipDelay

                    TapHandler {
                        acceptedButtons: Qt.RightButton
                        onTapped: root.openMenu(row.modelData, true, row)
                    }

                    contentItem: RowLayout {
                        spacing: Kirigami.Units.largeSpacing
                        opacity: row.modelData.found ? 1 : 0.5

                        Kirigami.Icon {
                            source: Office.FileFormats.iconName(row.modelData.kind)
                            Layout.preferredWidth: Kirigami.Units.iconSizes.medium
                            Layout.preferredHeight: Kirigami.Units.iconSizes.medium
                        }
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 0
                            Label {
                                Layout.fillWidth: true
                                text: row.modelData.name
                                textFormat: Text.PlainText
                                elide: Text.ElideMiddle
                            }
                            Label {
                                Layout.fillWidth: true
                                text: row.modelData.folder
                                textFormat: Text.PlainText
                                font: Kirigami.Theme.smallFont
                                opacity: 0.7
                                elide: Text.ElideLeft
                            }
                        }
                        Kirigami.Icon {
                            visible: row.modelData.pinned
                            source: "window-pin"
                            Layout.preferredWidth: Kirigami.Units.iconSizes.small
                            Layout.preferredHeight: Kirigami.Units.iconSizes.small
                        }
                        Label {
                            text: root.lineOf(row.modelData)
                            opacity: 0.7
                        }
                    }
                }
            }
        }
    }

    Menu {
        id: menu
        property var document: null
        MenuItem {
            text: i18n("Open")
            icon.name: "document-open"
            enabled: !!menu.document?.found
            onTriggered: root.openRequested(menu.document.url)
        }
        MenuItem {
            text: i18n("Open as a Copy")
            icon.name: "edit-copy"
            enabled: !!menu.document?.found && !menu.document.remote
            onTriggered: root.copyRequested(menu.document.url, menu.document.name)
        }
        MenuItem {
            text: i18n("Open Containing Folder")
            icon.name: "document-open-folder"
            enabled: !!menu.document?.found
            onTriggered: Office.FileManager.show(String(menu.document.url))
        }
        MenuItem {
            text: i18n("Versions…")
            icon.name: "view-history"
            // Also for one that is gone or will not open: its versions are kept apart from it.
            enabled: !!menu.document && Office.DocumentVersions.versionsOf(menu.document.url).length > 0
            onTriggered: root.versionsRequested(menu.document.url)
        }
        MenuSeparator {}
        MenuItem {
            text: menu.document?.pinned ? i18n("Unpin") : i18n("Pin to the Start")
            icon.name: menu.document?.pinned ? "window-unpin" : "window-pin"
            onTriggered: Office.RecentFiles.pin(menu.document.url, !menu.document.pinned)
        }
        MenuItem {
            text: i18n("Remove from Recent Documents")
            icon.name: "list-remove"
            onTriggered: Office.RecentFiles.forget(menu.document.url)
        }
    }
}
