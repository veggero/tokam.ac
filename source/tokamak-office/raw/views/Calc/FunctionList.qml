// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import Office as Office

// Functions to look for and read about; a click writes one in the cell.
ColumnLayout {
    id: root

    // One of FunctionIndex.kinds, or 0 for all of them, with their kinds to choose from.
    property int category: 0
    property int kind: root.category
    readonly property alias field: field
    signal picked(string name)
    // The margins around it at the sides: the rows and the line go through them, to the edges.
    property real sideMargin: 0

    readonly property var shown: {
        const typed = field.text.trim().toLowerCase()
        const found = Office.FunctionIndex.functions.filter(f => (root.kind === 0 || f.category === root.kind) && (typed === "" || f.name.toLowerCase().includes(typed) || f.text.toLowerCase().includes(typed)))
        if (typed === "") return found
        // The names that begin with it, the ones that have it, and what only speaks of it.
        const rank = f => { const at = f.name.toLowerCase().indexOf(typed); return at === 0 ? 0 : at > 0 ? 1 : 2 }
        return found.map(f => [rank(f), f]).sort((a, b) => a[0] - b[0] || a[1].name.localeCompare(b[1].name)).map(one => one[1])
    }
    readonly property var current: root.shown[list.currentIndex] ?? null
    onShownChanged: list.currentIndex = 0
    readonly property Office.OfficeDocument document: Office.Editing.document
    onDocumentChanged: Office.FunctionIndex.load(root.document)

    spacing: Kirigami.Units.smallSpacing

    Kirigami.SearchField {
        id: field
        Layout.fillWidth: true
        placeholderText: i18nc("@info:placeholder", "Find a function")
        Keys.onUpPressed: list.decrementCurrentIndex()
        Keys.onDownPressed: list.incrementCurrentIndex()
        Keys.onReturnPressed: if (root.current) root.picked(root.current.name)
        Keys.onEnterPressed: if (root.current) root.picked(root.current.name)
    }
    Office.OptionsCombo {
        visible: root.category === 0
        Layout.fillWidth: true
        options: [i18nc("@item:inlistbox kinds of functions", "All kinds"), ...Office.FunctionIndex.kinds.map(kind => kind.text)]
        storedIndex: Office.FunctionIndex.kinds.findIndex(kind => kind.id === root.kind) + 1
        onActivated: (index) => root.kind = index === 0 ? 0 : Office.FunctionIndex.kinds[index - 1].id
    }
    ScrollView {
        Layout.fillWidth: true
        Layout.leftMargin: -root.sideMargin
        Layout.rightMargin: -root.sideMargin
        Layout.fillHeight: true
        ListView {
            id: list
            clip: true
            model: root.shown
            boundsBehavior: Flickable.StopAtBounds
            highlightMoveDuration: 0
            delegate: ItemDelegate {
                id: row
                required property var modelData
                required property int index
                width: ListView.view.width
                highlighted: ListView.isCurrentItem
                text: modelData.name
                Accessible.description: modelData.text
                onHoveredChanged: if (hovered) list.currentIndex = index
                onClicked: root.picked(modelData.name)
                // Or two clicks would write two.
                onDoubleClicked: {}
            }
        }
    }
    Kirigami.Separator { Layout.fillWidth: true; Layout.leftMargin: -root.sideMargin; Layout.rightMargin: -root.sideMargin }
    Label {
        Layout.fillWidth: true
        text: root.current ? Office.FunctionIndex.call(root.current) : ""
        wrapMode: Text.Wrap
        maximumLineCount: 3
        elide: Text.ElideRight
    }
    Office.MutedLabel {
        Layout.fillWidth: true
        // The same room for every one, or the list would jump.
        Layout.preferredHeight: metrics.lineSpacing * 3
        FontMetrics { id: metrics; font: Kirigami.Theme.smallFont }
        text: root.current?.text ?? ""
        wrapMode: Text.Wrap
        elide: Text.ElideRight
        verticalAlignment: Text.AlignTop
        font: Kirigami.Theme.smallFont
    }
}
