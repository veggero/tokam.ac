// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtCore
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import Office as Office

// The shapes LibreOffice has, to draw on the document: a click picks one to
// draw, a double-click or Return puts it in the middle of what is seen.
//   popup: Office.ShapeGallery {}
//   popup: Office.ShapeGallery { categories: ["connectors"] }
Office.Popover {
    id: gallery

    // Only these of ShapeIndex; with one there is neither search nor headings.
    property var categories: []
    readonly property bool single: gallery.categories.length === 1
    readonly property int kind: Office.Editing.document?.kind ?? Office.OfficeDocument.Text
    readonly property int columns: 10
    signal picked(var shape)

    padding: Kirigami.Units.largeSpacing
    // Kept inside the window.
    margins: Kirigami.Units.smallSpacing

    readonly property var titles: ({
        recent: i18nc("@title:group shapes used lately", "Recent"), lines: i18nc("@title:group shapes", "Lines"), connectors: i18nc("@title:group shapes", "Connectors"),
        basic: i18nc("@title:group shapes", "Basic Shapes"), symbols: i18nc("@title:group shapes", "Symbols"), arrows: i18nc("@title:group shapes", "Block Arrows"),
        flowchart: i18nc("@title:group shapes", "Flowchart"), callouts: i18nc("@title:group shapes", "Callouts"), stars: i18nc("@title:group shapes", "Stars and Banners"),
        solids: i18nc("@title:group shapes", "3D Objects")
    })
    function nameOf(shape) { return Office.CommandCatalog.label(shape.command, gallery.kind).replace("…", "").replace(/^Flowchart: /, "") }

    // ---- the ones used lately

    property Settings kept: Settings { category: "Shapes" }
    property var recent: []
    function remember(command) {
        gallery.recent = [command, ...gallery.recent.filter(c => c !== command)].slice(0, gallery.columns)
        gallery.kept.setValue("recent", gallery.recent.join(" "))
    }

    // ---- what is shown: [{ id, title, shapes }]

    readonly property var offered: Office.ShapeIndex.categories.filter(c => (gallery.categories.length === 0 || gallery.categories.includes(c.id))
        // Text documents and sheets hold no 3D objects.
        && (c.id !== "solids" || gallery.kind === Office.OfficeDocument.Presentation || gallery.kind === Office.OfficeDocument.Drawing))
    readonly property var entries: Office.CommandCatalog.ready ? gallery.offered.reduce((all, c) => all.concat(c.shapes.map(shape => ({ id: shape.command, name: gallery.nameOf(shape), keywords: gallery.titles[c.id], shape: shape }))), []) : []
    readonly property var sections: {
        const query = search.text.trim()
        if (query !== "") {
            const found = Office.FuzzyMatch.rank(query, gallery.entries, gallery.recent).map(i => gallery.entries[i].shape)
            return found.length ? [{ id: "found", title: "", shapes: found }] : []
        }
        const recent = gallery.single ? [] : gallery.recent.map(command => Office.ShapeIndex.find(command)).filter(s => s && gallery.offered.some(c => c.shapes.includes(s)))
        return [...(recent.length ? [{ id: "recent", title: gallery.titles.recent, shapes: recent }] : []),
                ...gallery.offered.map(c => ({ id: c.id, title: gallery.single ? "" : gallery.titles[c.id], shapes: c.shapes }))]
    }

    // ---- the keyboard: the current shape is one of a section

    property int section: 0
    property int index: 0
    // The arrows left the search field.
    property bool moved: false
    readonly property var current: gallery.sections[gallery.section]?.shapes[gallery.index] ?? null
    function go(section, index) {
        gallery.section = section
        gallery.index = index
        gallery.moved = true
        const item = sectionItems.itemAt(section)?.shapeAt(index)
        if (!item) return
        const y = item.mapToItem(flickable.contentItem, 0, 0).y, room = item.height * 1.5
        flickable.contentY = Math.max(0, Math.min(flickable.contentHeight - flickable.height, Math.max(y + item.height + room - flickable.height, Math.min(flickable.contentY, y - room))))
    }
    function step(x, y) {
        const at = gallery.sections[gallery.section]
        if (!at) return
        const lastRow = (count) => Math.floor((count - 1) / gallery.columns)
        const column = gallery.index % gallery.columns, row = Math.floor(gallery.index / gallery.columns)
        const other = gallery.sections[gallery.section + (x || y)]
        if (x) {
            const next = gallery.index + x
            if (next >= 0 && next < at.shapes.length) gallery.go(gallery.section, next)
            else if (other) gallery.go(gallery.section + x, x > 0 ? 0 : other.shapes.length - 1)
        } else if (row + y >= 0 && row + y <= lastRow(at.shapes.length)) gallery.go(gallery.section, Math.min(at.shapes.length - 1, gallery.index + y * gallery.columns))
        else if (other) gallery.go(gallery.section + y, Math.min(other.shapes.length - 1, column + (y > 0 ? 0 : lastRow(other.shapes.length) * gallery.columns)))
    }
    function key(event) {
        const sideways = !gallery.moved && search.text !== ""
        switch (event.key) {
        case Qt.Key_Down: gallery.step(0, 1); break
        case Qt.Key_Up: gallery.step(0, -1); break
        case Qt.Key_Left: if (sideways) return; gallery.step(-1, 0); break
        case Qt.Key_Right: if (sideways) return; gallery.step(1, 0); break
        case Qt.Key_Return:
        case Qt.Key_Enter: if (gallery.current) gallery.take(gallery.current, true); break
        default: return
        }
        event.accepted = true
    }

    // ---- picking

    function take(shape, atOnce, on) {
        gallery.remember(shape.command)
        gallery.picked(shape)
        if (atOnce) drawer.putInMiddle(shape)
        else drawer.start(shape, on)
        // A second click still finds its button: one on a popover that is closing goes nowhere.
        if (atOnce) gallery.close()
        else away.restart()
    }
    Timer { id: away; interval: 250; onTriggered: gallery.close() }
    // A popup gives the keys back to who had them, after its last frame.
    onClosed: {
        if (drawer.shape) drawer.forceActiveFocus(Qt.OtherFocusReason)
        else Office.Editing.view?.forceActiveFocus(Qt.OtherFocusReason)
    }
    onAboutToShow: {
        gallery.recent = String(gallery.kept.value("recent", "")).split(" ").filter(c => c !== "")
        search.text = ""
        gallery.section = gallery.index = 0
        gallery.moved = false
        flickable.contentY = 0
    }
    ColumnLayout {
        spacing: Kirigami.Units.largeSpacing

        Office.ShapeDrawer { id: drawer; keepsKeys: !gallery.visible }

        Kirigami.SearchField {
            id: search
            visible: !gallery.single
            focus: visible
            Layout.fillWidth: true
            placeholderText: i18nc("@info:placeholder", "Search shapes")
            autoAccept: false
            onTextChanged: { gallery.section = gallery.index = 0; gallery.moved = false; flickable.contentY = 0 }
            Keys.onPressed: (event) => gallery.key(event)
        }
        Flickable {
            id: flickable
            readonly property int cell: Kirigami.Units.iconSizes.smallMedium + Kirigami.Units.smallSpacing * 2 + 2
            Layout.preferredWidth: cell * gallery.columns + (gallery.single ? 0 : bar.implicitWidth)
            Layout.preferredHeight: gallery.single ? contentHeight : Kirigami.Units.gridUnit * 19
            contentWidth: width
            contentHeight: column.implicitHeight
            boundsBehavior: Flickable.StopAtBounds
            clip: true
            focus: gallery.single
            Keys.onPressed: (event) => gallery.key(event)
            Kirigami.WheelHandler { target: flickable }
            ScrollBar.vertical: ScrollBar { id: bar; visible: flickable.contentHeight > flickable.height + 1 }

            Column {
                id: column
                width: parent.width
                spacing: Kirigami.Units.largeSpacing
                Repeater {
                    id: sectionItems
                    model: gallery.sections
                    Column {
                        id: sectionItem
                        required property int index
                        required property var modelData
                        function shapeAt(index) { return shapes.itemAt(index) }
                        spacing: Kirigami.Units.smallSpacing
                        Kirigami.ListSectionHeader {
                            visible: text !== ""
                            width: column.width
                            text: sectionItem.modelData.title
                        }
                        Grid {
                            columns: gallery.columns
                            Repeater {
                                id: shapes
                                model: sectionItem.modelData.shapes
                                ToolButton {
                                    id: button
                                    required property int index
                                    required property var modelData
                                    readonly property bool current: gallery.section === sectionItem.index && gallery.index === button.index && (gallery.moved || search.text !== "")
                                    width: flickable.cell
                                    height: flickable.cell
                                    focusPolicy: Qt.NoFocus
                                    checked: button.current
                                    display: AbstractButton.IconOnly
                                    text: Office.CommandCatalog.ready ? gallery.nameOf(button.modelData) : ""
                                    icon.source: Office.ShapeIndex.icon(button.modelData.icon)
                                    icon.width: Kirigami.Units.iconSizes.smallMedium
                                    icon.height: Kirigami.Units.iconSizes.smallMedium
                                    icon.color: Kirigami.Theme.textColor
                                    ToolTip.text: button.text
                                    // Not while a word is typed: it would be over the field.
                                    ToolTip.visible: button.hovered || (button.current && gallery.moved)
                                    ToolTip.delay: Kirigami.Units.toolTipDelay
                                    onClicked: gallery.take(button.modelData, false, button.mapToGlobal(button.pressX, button.pressY))
                                    onDoubleClicked: gallery.take(button.modelData, true)
                                }
                            }
                        }
                    }
                }
            }
            Kirigami.PlaceholderMessage {
                anchors.centerIn: parent
                width: parent.width - Kirigami.Units.gridUnit * 2
                visible: gallery.sections.length === 0
                text: i18n("Nothing matches “%1”", search.text.trim())
            }
        }
        Label {
            Layout.fillWidth: true
            Layout.preferredWidth: 0
            text: i18nc("@info how a shape picked is made", "Click one, then drag to draw it. Double-click to put it in the middle.")
            font: Kirigami.Theme.smallFont
            opacity: 0.7
            wrapMode: Text.WordWrap
        }
    }
}
