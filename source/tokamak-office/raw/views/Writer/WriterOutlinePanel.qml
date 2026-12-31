// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import Office as Office

// The headings of the text, the one the caret is under lit, and what is looked
// for in it, in their place while something is typed in the field.
FocusScope {
    id: root

    required property Item writer
    readonly property Office.OfficeDocument document: root.writer.document
    readonly property Item view: root.writer.view
    readonly property bool searching: field.text.trim() !== ""

    Office.OfficeQuery {
        id: outline
        document: root.document
        script: "writer.outline"
        follows: Office.OfficeQuery.Content
        active: root.visible
    }
    readonly property var headings: outline.value ?? []
    // Where the caret is in the text, in 1/100 mm from its top.
    readonly property real caretAt: (root.view.caretPlace.y + root.view.caretPlace.height) / 1440 * 2540
    readonly property int current: root.headings.filter(heading => heading.y >= 0 && heading.y <= root.caretAt).length - 1

    function go(index) {
        const heading = root.headings[index]
        root.document.call("writer.goTo", { mark: heading.mark })
        if (heading.y >= 0) root.view.show(Qt.rect(0, Math.round(heading.y / 2540 * 1440), 1, 1), true)
    }
    // Moves a heading and what is under it: `how` is { by } or { to }.
    function move(row, how) { root.document.call("writer.moveHeading", Object.assign({ index: root.headings[row].index }, how), () => outline.refresh()) }
    function setLevel(row, by) { root.document.call("writer.levelHeading", { index: root.headings[row].index, by: by }, () => outline.refresh()) }
    // The row after a heading and what is under it.
    function endOf(row) {
        const level = root.headings[row]?.level ?? 0
        const end = root.headings.findIndex((heading, i) => i > row && heading.level <= level)
        return end < 0 ? root.headings.length : end
    }

    Office.OfficeQuery {
        id: search
        document: root.document
        script: "writer.search"
        arguments: ({ text: field.text.trim() })
        follows: Office.OfficeQuery.Content
        active: root.visible && root.searching
    }
    readonly property var found: root.searching ? search.value?.found ?? [] : []
    function pickFound(index) {
        results.currentIndex = index
        root.document.call("writer.selectFound", { text: field.text.trim(), index: index })
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        Kirigami.SearchField {
            id: field
            objectName: "findInDocument"
            placeholderText: i18n("Find in document")
            focusSequences: []
            Layout.fillWidth: true
            Layout.margins: Kirigami.Units.largeSpacing
            delaySearch: true
            Keys.onDownPressed: (root.searching ? results : list).forceActiveFocus(Qt.TabFocusReason)
            Keys.onReturnPressed: if (root.found.length) root.pickFound((results.currentIndex + 1) % root.found.length)
            Keys.onEscapePressed: { field.clear(); root.view.forceActiveFocus() }
            onTextChanged: results.currentIndex = -1
        }

        MutedText {
            visible: root.searching && search.value !== undefined
            text: (search.value?.count ?? 0) === 0 ? i18n("Not in this document") : i18np("%1 place", "%1 places", search.value.count)
        }

        ScrollView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: !root.searching
            ScrollBar.horizontal.policy: ScrollBar.AlwaysOff

            Office.RowListView {
                id: list
                model: root.headings
                clip: true
                keyNavigationEnabled: true
                activeFocusOnTab: true
                Accessible.role: Accessible.List
                Accessible.name: i18n("Headings")
                currentIndex: root.current
                onCurrentIndexChanged: if (!activeFocus) positionViewAtIndex(currentIndex, ListView.Contain)
                Keys.onReturnPressed: root.go(currentIndex)
                Keys.onPressed: (event) => {
                    if (currentIndex < 0 || event.modifiers !== Qt.AltModifier) return
                    if (event.key === Qt.Key_Up) root.move(currentIndex, { by: -1 })
                    else if (event.key === Qt.Key_Down) root.move(currentIndex, { by: 1 })
                    else if (event.key === Qt.Key_Left) root.setLevel(currentIndex, -1)
                    else if (event.key === Qt.Key_Right) root.setLevel(currentIndex, 1)
                    else return
                    event.accepted = true
                }
                // The row dragged, and the one it would go before: -1 for none.
                property int dragged: -1
                property int target: -1
                function dropAt(y) {
                    const row = list.indexAt(1, y)
                    const at = row < 0 ? (y < 0 ? 0 : list.count) : y > list.itemAtIndex(row).y + list.itemAtIndex(row).height / 2 ? row + 1 : row
                    list.target = at >= list.dragged && at <= root.endOf(list.dragged) ? -1 : at
                }
                Rectangle {
                    parent: list.contentItem
                    readonly property Item before: list.target >= 0 ? list.itemAtIndex(Math.min(list.target, list.count - 1)) : null
                    visible: before !== null
                    z: 2
                    x: Kirigami.Units.smallSpacing
                    y: before ? before.y + (list.target >= list.count ? before.height : 0) - 1 : 0
                    width: list.width - x * 2
                    height: 2
                    radius: 1
                    color: Kirigami.Theme.highlightColor
                }
                // The rows are the document's, replaced as a whole when it changes.
                add: null
                remove: null
                displaced: null
                delegate: ItemDelegate {
                    id: row
                    required property int index
                    required property var modelData
                    readonly property color ink: row.highlighted ? Kirigami.Theme.highlightedTextColor : Kirigami.Theme.textColor
                    width: ListView.view.width
                    highlighted: row.index === root.current
                    text: (row.modelData.number !== "" ? row.modelData.number + "  " : "") + row.modelData.text
                    onClicked: { root.go(row.index); root.view.forceActiveFocus() }
                    contentItem: RowLayout {
                        spacing: Kirigami.Units.largeSpacing
                        Label {
                            id: name
                            text: row.text
                            font.weight: row.modelData.level === 1 ? Font.DemiBold : Font.Normal
                            color: row.ink
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                            Layout.leftMargin: (row.modelData.level - 1) * Kirigami.Units.gridUnit
                        }
                        Label {
                            text: row.modelData.page > 0 ? row.modelData.page : ""
                            font: Kirigami.Theme.smallFont
                            color: row.highlighted ? row.ink : Kirigami.Theme.disabledTextColor
                        }
                    }
                    ToolTip.text: name.text
                    ToolTip.visible: row.hovered && name.truncated
                    ToolTip.delay: Kirigami.Units.toolTipDelay
                    TapHandler { acceptedButtons: Qt.RightButton; onTapped: actions.openFor(row.index) }
                    opacity: list.dragged >= 0 && row.index >= list.dragged && row.index < root.endOf(list.dragged) ? 0.5 : 1
                    DragHandler {
                        target: null
                        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad | PointerDevice.Stylus
                        onActiveChanged: {
                            if (active) list.dragged = row.index
                            else {
                                const from = list.dragged, to = list.target
                                list.dragged = list.target = -1
                                if (to >= 0) root.move(from, { to: root.headings[to]?.index ?? 1e6 })
                            }
                        }
                        onCentroidChanged: if (active) list.dropAt(row.mapToItem(list.contentItem, centroid.position).y)
                    }
                }
            }
        }

        ScrollView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: root.searching
            ScrollBar.horizontal.policy: ScrollBar.AlwaysOff

            ListView {
                id: results
                model: root.found
                clip: true
                activeFocusOnTab: true
                currentIndex: -1
                Accessible.role: Accessible.List
                Accessible.name: i18n("Places found")
                onActiveFocusChanged: if (activeFocus && currentIndex < 0 && count > 0) root.pickFound(0)
                Keys.onUpPressed: if (currentIndex > 0) root.pickFound(currentIndex - 1); else field.forceActiveFocus()
                Keys.onDownPressed: if (currentIndex < count - 1) root.pickFound(currentIndex + 1)
                Keys.onReturnPressed: root.view.forceActiveFocus()
                Keys.onEscapePressed: { field.clear(); root.view.forceActiveFocus() }
                delegate: ItemDelegate {
                    id: result
                    required property int index
                    required property var modelData
                    function escaped(text) { return text.replace(/&/g, "&amp;").replace(/</g, "&lt;") }
                    width: ListView.view.width
                    highlighted: result.index === results.currentIndex
                    text: result.modelData.before + result.modelData.match + result.modelData.after
                    onClicked: root.pickFound(result.index)
                    contentItem: Label {
                        textFormat: Text.StyledText
                        text: result.escaped(result.modelData.before) + "<b>" + result.escaped(result.modelData.match) + "</b>" + result.escaped(result.modelData.after)
                        color: result.highlighted ? Kirigami.Theme.highlightedTextColor : Kirigami.Theme.textColor
                        wrapMode: Text.Wrap
                        maximumLineCount: 2
                        elide: Text.ElideRight
                    }
                }
            }
        }
    }

    component MutedText: Office.MutedLabel {
        Layout.fillWidth: true
        Layout.leftMargin: Office.SettingStyle.panelMargin
        Layout.bottomMargin: Kirigami.Units.smallSpacing
    }

    // Until there is something to list.
    Kirigami.PlaceholderMessage {
        anchors.centerIn: parent
        width: parent.width - Kirigami.Units.gridUnit * 2
        visible: !root.searching && outline.value !== undefined && root.headings.length === 0
        icon.name: "view-list-tree"
        text: i18n("No headings")
        explanation: i18n("The headings of the text show here.")
    }

    Office.MenuLoader {
        id: actions
        property int row: -1
        readonly property var heading: root.headings[actions.row] ?? ({ level: 1 })
        function openFor(row) { actions.row = row; actions.load().popup() }
        sourceComponent: Menu {
            MenuItem { text: i18nc("@action:inmenu a heading becomes one of the level above", "Raise Level"); icon.name: "format-indent-less"; enabled: actions.heading.level > 1; onTriggered: root.setLevel(actions.row, -1) }
            MenuItem { text: i18nc("@action:inmenu a heading becomes one of the level under", "Lower Level"); icon.name: "format-indent-more"; enabled: actions.heading.level < 10; onTriggered: root.setLevel(actions.row, 1) }
            MenuSeparator {}
            MenuItem { text: i18nc("@action:inmenu a chapter", "Move Up"); icon.name: "arrow-up"; enabled: actions.row > 0; onTriggered: root.move(actions.row, { by: -1 }) }
            MenuItem { text: i18nc("@action:inmenu a chapter", "Move Down"); icon.name: "arrow-down"; enabled: root.endOf(actions.row) < root.headings.length; onTriggered: root.move(actions.row, { by: 1 }) }
        }
    }
}
