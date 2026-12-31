// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import Office as Office

// Every comment of a workbook, by sheet; a click goes to its cell.
ListView {
    id: list

    required property Office.CellComments comments
    readonly property var names: Office.Editing.document?.partNames ?? []

    // The first of each sheet says which it is.
    model: list.comments.ordered.map((thread, i, all) => Object.assign({ sheet: thread.raw.tab !== all[i - 1]?.raw.tab ? list.names[thread.raw.tab] ?? "" : "" }, thread))
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    highlightMoveDuration: 0
    currentIndex: list.comments.ordered.findIndex(thread => thread.id === list.comments.held)
    activeFocusOnTab: true
    Accessible.role: Accessible.List
    Accessible.name: i18n("Comments")
    ScrollBar.vertical: ScrollBar {}
    Kirigami.WheelHandler { target: list }

    delegate: Column {
        id: place
        required property var modelData
        required property int index
        width: ListView.view.width
        Kirigami.ListSectionHeader { visible: text !== ""; width: parent.width; text: place.modelData.sheet }
        ItemDelegate {
            id: row
            width: parent.width
            highlighted: place.ListView.isCurrentItem
            readonly property color ink: highlighted ? Kirigami.Theme.highlightedTextColor : Kirigami.Theme.textColor
            readonly property rect cell: list.comments.cellOf(place.modelData)
            text: list.comments.store.plain(place.modelData.text)
            Accessible.description: place.modelData.author
            onClicked: list.comments.take(list.comments.ordered[place.index])
            contentItem: ColumnLayout {
                spacing: 0
                RowLayout {
                    spacing: Kirigami.Units.smallSpacing
                    Label { text: Office.Editing.view.sheet.rangeName(Qt.rect(row.cell.x, row.cell.y, 1, 1)); color: row.ink; font.weight: Font.DemiBold }
                    Label { text: place.modelData.author; color: row.ink; opacity: 0.7; elide: Text.ElideRight; Layout.fillWidth: true }
                }
                Label { text: row.text; color: row.ink; textFormat: Text.PlainText; wrapMode: Text.Wrap; maximumLineCount: 4; elide: Text.ElideRight; Layout.fillWidth: true }
            }
        }
    }

    Kirigami.PlaceholderMessage {
        anchors.centerIn: parent
        width: parent.width - Kirigami.Units.gridUnit * 2
        visible: list.count === 0
        icon.name: "edit-comment"
        text: i18n("No comments")
        helpfulAction: Kirigami.Action { text: i18n("Add Comment"); icon.name: "list-add"; onTriggered: list.comments.write() }
    }
}
