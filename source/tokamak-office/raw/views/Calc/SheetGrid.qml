// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import org.kde.kirigami as Kirigami
import Office as Office

// A sheet: its cells with the names of its columns and rows around them.
Item {
    id: grid

    readonly property alias view: area.view
    readonly property alias area: area
    readonly property Office.OfficeDocument document: Office.Editing.document
    readonly property bool mirrored: grid.view.sheet.mirrored
    property bool headers: true
    // The group of rows the cursor is in, or else that of columns.
    function fold(folded) { return rows.foldAt(grid.view.cursorCells.y, folded) || columns.foldAt(grid.view.cursorCells.x, folded) }
    function find(text) { area.find(text) }

    Kirigami.Theme.inherit: false
    Kirigami.Theme.colorSet: Kirigami.Theme.Window

    // LibreOffice draws the cells: on the color of the window around them.
    readonly property bool dark: Kirigami.ColorUtils.brightnessForColor(Kirigami.Theme.backgroundColor) === Kirigami.ColorUtils.Dark
    readonly property var colors: ({ dark: grid.dark, sheet: String(Kirigami.Theme.backgroundColor), lines: String(grid.mixed(Kirigami.Theme.backgroundColor, Kirigami.Theme.textColor, 0.08)) })
    Office.OfficeQuery { document: grid.document; script: "calc.setColors"; arguments: grid.colors; follows: Office.OfficeQuery.Nothing }
    readonly property color headerColor: grid.mixed(Kirigami.Theme.backgroundColor, "black", grid.dark ? 0.25 : 0.045)
    function mixed(from, to, how) { return Kirigami.ColorUtils.linearInterpolation(from, to, how) }

    component Header: Office.SheetHeader {
        view: area.view
        font: Kirigami.Theme.smallFont
        color: grid.headerColor
        textColor: Kirigami.Theme.disabledTextColor
        lineColor: grid.mixed(grid.headerColor, Kirigami.Theme.textColor, 0.18)
        touchedColor: Qt.tint(grid.headerColor, Qt.alpha(Kirigami.Theme.highlightColor, 0.2))
        pickedColor: Qt.tint(grid.headerColor, Qt.alpha(Kirigami.Theme.highlightColor, 0.4))
        pickedTextColor: Kirigami.Theme.textColor
        accentColor: Kirigami.Theme.highlightColor
        // In 1/100 mm; the ones selected with it go with it.
        onResized: (index, twips) => {
            grid.document.call("calc.setSize", { vertical, spans: pickedWith(index), size: Math.round(twips * 2540 / 1440), title: vertical ? i18n("Row Height") : i18n("Column Width") })
        }
        onFoldAsked: (change) => grid.document.call("calc.fold", Object.assign({ title: change.folded ? i18n("Fold Group") : i18n("Open Group") }, change))
        onFitAsked: (index) => fit(index)
        onNamed: (first, last) => {
            grid.document.run("GoToCell", { ToPoint: vertical ? (first + 1) + ":" + (last + 1) : grid.view.sheet.columnName(first) + ":" + grid.view.sheet.columnName(last) })
        }
        onMenuAsked: (index, at) => {
            menu.index = index
            menu.header = this
            menu.load().popup(this, at)
        }
        function fit(index) {
            grid.document.call("calc.fitSize", { vertical, spans: pickedWith(index), title: vertical ? i18n("Fit Row Height") : i18n("Fit Column Width") })
        }
    }

    // What can be done with columns, or rows.
    Office.MenuLoader {
        id: menu
        property int index: 0
        property Item header: null
        sourceComponent: menu.header === rows ? rowMenu : columnMenu
    }
    component HeaderMenu: Office.CommandMenu {
        onClosed: grid.view.forceActiveFocus()
    }
    Component {
        id: columnMenu
        HeaderMenu {
            commands: ["Cut", "Copy", "Paste", "",
                { command: "InsertColumnsBefore", label: i18n("Insert Columns Before") }, { command: "InsertColumnsAfter", label: i18n("Insert Columns After") },
                { command: "DeleteColumns", label: i18n("Delete Columns") }, { command: "ClearContents", label: i18n("Clear Contents") }, "",
                { command: "ColumnWidth", label: i18n("Column Width…") }, { command: "SetOptimalColumnWidth", label: i18n("Fit Width"), run: () => columns.fit(menu.index) },
                { command: "HideColumn", label: i18n("Hide Columns") }, { command: "ShowColumn", label: i18n("Show Columns") }, "",
                { command: "FormatCellDialog", label: i18n("Format Cells…") }]
        }
    }
    Component {
        id: rowMenu
        HeaderMenu {
            commands: ["Cut", "Copy", "Paste", "",
                { command: "InsertRowsBefore", label: i18n("Insert Rows Above") }, { command: "InsertRowsAfter", label: i18n("Insert Rows Below") },
                { command: "DeleteRows", label: i18n("Delete Rows") }, { command: "ClearContents", label: i18n("Clear Contents") }, "",
                { command: "RowHeight", label: i18n("Row Height…") }, { command: "SetOptimalRowHeight", label: i18n("Fit Height"), run: () => rows.fit(menu.index) },
                { command: "HideRow", label: i18n("Hide Rows") }, { command: "ShowRow", label: i18n("Show Rows") }, "",
                { command: "FormatCellDialog", label: i18n("Format Cells…") }]
        }
    }

    // Selects everything; before it, how many levels of the groups are open.
    AbstractButton {
        id: corner
        visible: grid.headers
        x: rows.x + (grid.mirrored ? 0 : rows.gutter)
        y: columns.gutter
        width: rows.width - rows.gutter
        height: columns.height - columns.gutter
        hoverEnabled: true
        focusPolicy: Qt.NoFocus
        text: i18n("Select All")
        ToolTip.text: text
        ToolTip.visible: hovered
        ToolTip.delay: Kirigami.Units.toolTipDelay
        onClicked: { grid.document.run("SelectAll"); grid.view.forceActiveFocus() }
        background: Rectangle {
            color: corner.down ? columns.pickedColor : corner.hovered ? columns.touchedColor : columns.color
            Rectangle { width: parent.width; height: 1; anchors.bottom: parent.bottom; color: columns.lineColor }
            Rectangle { width: 1; height: parent.height; x: grid.mirrored ? 0 : parent.width - 1; color: columns.lineColor }
        }
        contentItem: Canvas {
            onPaint: {
                const c = getContext("2d"), size = 8, x = grid.mirrored ? 5 : width - 5, y = height - 5, back = grid.mirrored ? size : -size
                c.reset()
                c.fillStyle = Qt.alpha(columns.textColor, 0.4)
                c.moveTo(x, y); c.lineTo(x + back, y); c.lineTo(x, y - size)
                c.fill()
            }
            Connections { target: columns; function onColorsChanged() { corner.contentItem.requestPaint() } }
        }
        padding: 0
    }
    component LevelButtons: Repeater {
        id: buttons
        required property Item header
        model: grid.headers && buttons.header.levels ? buttons.header.levels + 1 : 0
        AbstractButton {
            id: button
            required property int index
            readonly property real along: 2 + index * buttons.header.levelStep
            x: buttons.header.vertical ? rows.x + (grid.mirrored ? rows.width - along - width - 2 : along) : corner.x + Math.round((corner.width - width) / 2)
            y: buttons.header.vertical ? corner.y + Math.round((corner.height - height) / 2) : along
            width: buttons.header.levelStep - 2
            height: width
            focusPolicy: Qt.NoFocus
            hoverEnabled: true
            text: index + 1
            onClicked: buttons.header.showLevel(index)
            ToolTip.text: index === 0 ? i18n("Fold all the groups") : i18np("Open the groups of the first level", "Open the groups of the first %1 levels", index)
            ToolTip.visible: hovered
            ToolTip.delay: Kirigami.Units.toolTipDelay
            background: Rectangle {
                radius: 2
                color: button.down ? columns.pickedColor : button.hovered ? columns.touchedColor : "transparent"
                border.width: 1
                border.color: Qt.alpha(columns.textColor, 0.5)
            }
            contentItem: Text {
                text: button.text
                font.pixelSize: button.height - 4
                color: columns.textColor
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
            }
            padding: 0
        }
    }
    LevelButtons { header: columns }
    LevelButtons { header: rows }

    Header {
        id: columns
        x: area.x
        width: area.view.width
        height: grid.headers ? implicitHeight : 0
        visible: grid.headers
    }
    Header {
        id: rows
        vertical: true
        x: grid.mirrored ? grid.width - width : 0
        y: area.y
        width: grid.headers ? implicitWidth : 0
        height: area.view.height
        visible: grid.headers
    }
    Office.DocumentArea {
        id: area
        focus: true
        x: grid.mirrored ? 0 : rows.width
        y: columns.height
        width: grid.width - rows.width
        height: grid.height - columns.height
    }

    // Where the edge being dragged will be, and what that makes.
    component Guide: Rectangle {
        id: guide
        required property Item header
        readonly property real at: guide.header.resizing ? guide.header.resizeAt : 0
        visible: guide.header.resizing
        color: Kirigami.Theme.highlightColor
        x: guide.header.vertical ? area.x : columns.x + (grid.mirrored ? columns.width - at : at) - 1
        y: guide.header.vertical ? rows.y + at - 1 : columns.y
        width: guide.header.vertical ? grid.view.width : 1
        height: guide.header.vertical ? 1 : grid.height
        ToolTip {
            // A window does not go along with the line.
            parent: grid
            visible: guide.visible && guide.at > 0
            delay: 0
            timeout: -1
            x: guide.x + (guide.header.vertical ? Kirigami.Units.largeSpacing : Kirigami.Units.smallSpacing)
            y: guide.y + (guide.header.vertical ? -height - Kirigami.Units.smallSpacing : rows.y + Kirigami.Units.smallSpacing)
            text: guide.header.resizeTo === 0 ? i18n("Hide")
                : i18nc("%1 a number, %2 its unit", "%1 %2", (guide.header.resizeTo * 2540 / 1440 / Office.Units.hundredths).toLocaleString(Qt.locale(), "f", Office.Units.decimals), Office.Units.name)
        }
    }
    Guide { header: columns }
    Guide { header: rows }
}
