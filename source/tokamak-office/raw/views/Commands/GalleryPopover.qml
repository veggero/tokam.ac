// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import Office as Office

// Everything there is to pick from as pictures with their names, by group:
//   GalleryPopover { sections: [{ title, entries: [{ id, text }] }]; picture: Component; onPicked: (entry) => … }
// `picture` is made in a Loader that has `entry` and `playing`. `header` goes above the groups.
Office.Popover {
    id: root

    property var sections: []
    // What is searched through, where that is more than what is shown.
    property var searched: root.sections
    property string current: ""
    property Component picture
    property Component header
    property bool searchable: false
    property string placeholderText
    property real tileWidth: Kirigami.Units.gridUnit * 5
    property int columns: 5
    // It stays open for another unless told to go.
    property bool closes: true
    signal picked(var entry)

    readonly property var found: {
        if (query.text.trim() === "") return root.sections
        const all = root.searched.reduce((all, section) => all.concat(section.entries.map(entry => Object.assign({ name: entry.text, keywords: section.title }, entry))), [])
        const ranked = Office.FuzzyMatch.rank(query.text, all).map(at => all[at])
        return ranked.length ? [{ title: "", entries: ranked }] : []
    }
    // A line of the list is a title or as many tiles as fit across.
    readonly property var lines: {
        // Never none across, as while what it depends on changes: this would not end.
        const lines = [], across = Math.max(1, root.columns)
        for (const section of root.found) {
            if (!section.entries.length) continue
            if (section.title) lines.push({ title: section.title, entries: [] })
            for (let i = 0; i < section.entries.length; i += across) lines.push({ title: "", entries: section.entries.slice(i, i + across) })
        }
        return lines
    }
    // Where the keyboard is.
    property int line: -1
    property int column: 0
    function step(lines, columns) {
        if (columns) {
            const all = root.lines[root.line]?.entries.length ?? 0
            if (root.column + columns >= 0 && root.column + columns < all) { root.column += columns; return }
            lines = columns
            root.column = columns > 0 ? 0 : root.columns
        }
        let at = root.line + lines
        while (root.lines[at]?.title) at += lines
        if (!root.lines[at]) return lines < 0 && root.searchable ? query.forceActiveFocus() : undefined
        root.line = at
        root.column = Math.min(root.column, root.lines[at].entries.length - 1)
        list.positionViewAtIndex(at > 0 && root.lines[at - 1].title ? at - 1 : at, ListView.Contain)
    }
    function pick(entry) {
        if (!entry) return
        root.picked(entry)
        if (root.closes) root.close()
    }
    function begin() {
        root.line = root.lines.findIndex(line => line.entries.some(entry => String(entry.id) === root.current))
        root.column = Math.max(0, root.lines[root.line]?.entries.findIndex(entry => String(entry.id) === root.current) ?? 0)
        if (root.line > 0) list.positionViewAtIndex(root.line, ListView.Center)
    }
    padding: Kirigami.Units.smallSpacing * 2
    margins: Kirigami.Units.smallSpacing
    onAboutToShow: {
        query.text = ""
        root.begin()
        if (root.searchable) query.forceActiveFocus()
        else list.forceActiveFocus()
    }

    ColumnLayout {
        spacing: Kirigami.Units.smallSpacing * 1.5
        anchors.fill: parent

        Kirigami.SearchField {
            id: query
            visible: root.searchable
            autoAccept: false
            placeholderText: root.placeholderText
            Layout.fillWidth: true
            onTextChanged: {
                root.line = -1
                root.column = 0
                if (text !== "") root.step(1, 0)
            }
            Keys.onDownPressed: { if (root.line < 0) root.step(1, 0); list.forceActiveFocus() }
            Keys.onReturnPressed: root.pick(root.lines[root.line]?.entries[root.column])
            Keys.onEnterPressed: root.pick(root.lines[root.line]?.entries[root.column])
        }
        Loader {
            visible: !!root.header && query.text === ""
            sourceComponent: root.header
            Layout.fillWidth: true
        }

        ListView {
            id: list
            Layout.preferredWidth: root.tileWidth * root.columns + (root.searchable || contentHeight > Layout.preferredHeight ? Kirigami.Units.gridUnit : 0)
            // As tall as what is in it, up to a point; one to search in keeps its height.
            Layout.preferredHeight: Math.min(Math.max(contentHeight, root.searchable ? Kirigami.Units.gridUnit * 18 : 0), Kirigami.Units.gridUnit * 30, (root.parent?.Window.height ?? 800) * 0.7)
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: root.lines
            activeFocusOnTab: true
            ScrollBar.vertical: ScrollBar {}
            Kirigami.WheelHandler { target: list }
            onActiveFocusChanged: if (activeFocus && root.line < 0) root.step(1, 0)
            Keys.onPressed: (event) => {
                event.accepted = true
                switch (event.key) {
                case Qt.Key_Left: return root.step(0, -1)
                case Qt.Key_Right: return root.step(0, 1)
                case Qt.Key_Up: return root.step(-1, 0)
                case Qt.Key_Down: return root.step(1, 0)
                case Qt.Key_Return: case Qt.Key_Enter: case Qt.Key_Space: return root.pick(root.lines[root.line]?.entries[root.column])
                }
                if (root.searchable && /^[\p{L}\d]$/u.test(event.text)) {
                    query.forceActiveFocus()
                    query.text += event.text
                } else event.accepted = false
            }

            delegate: Item {
                id: lineItem
                required property var modelData
                required property int index
                width: ListView.view.width
                height: modelData.title ? title.implicitHeight : tiles.height
                Kirigami.ListSectionHeader {
                    id: title
                    visible: !!lineItem.modelData.title
                    width: parent.width
                    text: lineItem.modelData.title
                }
                Row {
                    id: tiles
                    Repeater {
                        model: lineItem.modelData.entries
                        Office.GalleryTile {
                            required property var modelData
                            required property int index
                            width: root.tileWidth
                            entry: modelData
                            picture: root.picture
                            current: String(modelData.id) === root.current
                            focused: list.activeFocus && root.line === lineItem.index && root.column === index
                            onClicked: root.pick(modelData)
                        }
                    }
                }
            }

            Kirigami.PlaceholderMessage {
                anchors.centerIn: parent
                width: parent.width - Kirigami.Units.gridUnit * 2
                visible: list.count === 0 && query.text !== ""
                text: i18n("Nothing matches “%1”", query.text.trim())
            }
        }
    }
}
