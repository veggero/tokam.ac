// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import Office as Office

// A workbook: the line its cells are written in, its sheets, its panel.
FocusScope {
    id: root

    readonly property Office.OfficeDocument document: Office.Editing.document
    readonly property alias view: grid.view
    readonly property alias area: grid.area
    readonly property alias panels: frame
    readonly property var tabs: [
        { id: "home", text: i18nc("@title:tab", "Home"), row: homeRow },
        { id: "insert", text: i18nc("@title:tab", "Insert"), row: insertRow },
        { id: "layout", text: i18nc("@title:tab", "Layout"), row: layoutRow },
        { id: "formulas", text: i18nc("@title:tab", "Formulas"), row: formulasRow },
        { id: "data", text: i18nc("@title:tab", "Data"), row: dataRow },
        { id: "review", text: i18nc("@title:tab", "Review"), row: reviewRow },
        { id: "view", text: i18nc("@title:tab", "View"), row: viewRow },
        { id: "tools", text: i18nc("@title:tab", "Tools"), row: toolsRow }
    ]
    Component { id: homeRow; Office.CalcHomeRow { calc: root } }
    Component { id: insertRow; Office.CalcInsertRow { calc: root } }
    Component { id: layoutRow; Office.CalcLayoutRow { calc: root } }
    Component { id: formulasRow; Office.CalcFormulasRow { calc: root } }
    Component { id: dataRow; Office.CalcDataRow { calc: root } }
    Component { id: reviewRow; Office.CalcReviewRow { calc: root } }
    Component { id: viewRow; Office.CalcViewRow { calc: root } }
    Component { id: toolsRow; Office.CalcToolsRow { calc: root } }
    // Those of a picture, a chart or a shape selected on the sheet.
    readonly property var contextTabs: {
        if (root.view.object.rect !== undefined && formulaQuery.value) return [{ id: "formula", text: i18nc("@title:tab", "Formula"), row: formulaRow }]
        if (root.chart) return [{ id: "chart", text: i18nc("@title:tab", "Chart"), row: chartRow }]
        switch (root.document?.context ?? "") {
        case "Graphic": return [{ id: "picture", text: i18nc("@title:tab", "Picture"), row: imageRow }]
        case "OLE": return [{ id: "shape", text: i18nc("@title:tab", "Object"), row: shapeRow }]
        case "Draw":
        case "DrawText":
        case "DrawLine":
        case "DrawFontwork":
        case "MultiObject":
        case "Media": return [{ id: "shape", text: i18nc("@title:tab", "Shape"), row: shapeRow }]
        }
        return []
    }
    // A formula of LibreOffice Math: one just put in is written at once.
    property bool formulaAsked: false
    function insertFormula() {
        root.formulaAsked = true
        root.document.call("math.insertFormula", { text: "{a} over {b}", title: i18nc("@action:undo", "Insert Formula") })
    }
    onContextTabsChanged: if (root.formulaAsked && root.contextTabs.some(tab => tab.id === "formula")) Qt.callLater(() => Office.Editing.editor.pickTab("formula"))
    Office.OfficeQuery { id: formulaQuery; document: root.document; script: "math.readFormula"; active: root.view.object.rect !== undefined }
    Component { id: formulaRow; Office.FormulaRow { editor: root; script: "math" } }
    readonly property var chart: chartQuery.value ?? null
    Office.OfficeQuery { id: chartQuery; document: root.document; script: "calc.chart" }
    function changeChart(command) {
        root.document.call("calc.editChart", {}, () => { root.document.run(command); chartQuery.refresh() })
    }
    Component { id: chartRow; Office.CalcChartRow { calc: root } }
    Component { id: imageRow; Office.ImageRow {} }
    Component { id: shapeRow; Office.ShapeRow {} }
    readonly property Component footer: Component { Office.CalcFooter {} }
    readonly property Component trailing: Component {
        Office.ToggleButton {
            text: i18n("Comments")
            icon.name: "edit-comment"
            on: frame.shows("comments")
            onClicked: frame.toggle("comments")
            ToolTip.text: root.comments.length > 0 ? i18np("%1 comment in the workbook", "%1 comments in the workbook", root.comments.length) : i18n("The comments of the workbook")
        }
    }
    function find(text) { grid.find(text) }

    // How the selected cells look; its properties are null where they differ, and it has none while an object is selected.
    readonly property var cells: cellQuery.value ?? {}
    readonly property var styles: styleQuery.value ?? []
    property bool allStyles: false
    // The rules of conditional formatting of the sheet.
    readonly property var rules: ruleQuery.value ?? []

    Office.OfficeQuery { id: cellQuery; document: root.document; script: "calc.cells" }
    Office.OfficeQuery { id: styleQuery; document: root.document; script: "calc.styles"; arguments: ({ all: root.allStyles }); follows: Office.OfficeQuery.Content }
    Office.OfficeQuery { id: ruleQuery; document: root.document; script: "rules.rules" }
    function refresh() {
        cellQuery.refresh()
        modeQuery.refresh()
        styleQuery.refresh()
        ruleQuery.refresh()
    }

    // Sets LibreOffice's properties of the selected cells; what is shown changes at once.
    function setCells(values, title) {
        const names = { HoriJustify: "horizontal", VertJustify: "vertical", ParaIndent: "indent", IsTextWrapped: "wrapped", ShrinkToFit: "shrunk", RotateAngle: "turned", Orientation: "stacked" }
        const expected = {}
        for (const name in values) expected[names[name]] = values[name]
        cellQuery.expect(expected)
        root.document.call("calc.setCells", { values: values, title: title }, () => cellQuery.refresh())
    }
    function setFormat(call, title, then) {
        root.document.call("calc.setFormat", Object.assign({ title: title }, call), (done) => {
            cellQuery.refresh()
            if (then) then(done)
        })
    }

    // What is on or off, as calc.modes has it.
    readonly property var modes: modeQuery.value ?? {}
    Office.OfficeQuery { id: modeQuery; document: root.document; script: "calc.modes" }
    Binding { target: root.view.sheet; property: "mirrored"; value: root.modes.backward ?? false }
    function setView(values) {
        root.document.call("calc.setView", { values: values }, () => modeQuery.refresh())
        root.view.forceActiveFocus()
    }
    function calculateAlways(on) { root.document.call("calc.calculateAlways", { on: on }, () => modeQuery.refresh()) }
    function freeze(columns, rows) {
        root.document.run("FreezePanesColumn", { Index: columns })
        root.document.run("FreezePanesRow", { Index: rows })
    }
    property bool barShown: true
    // The pages over the cells: LibreOffice's own don't come out right on tiles.
    property bool paged: false
    readonly property var own: ({ PagebreakMode: () => root.paged = true, NormalViewMode: () => root.paged = false, InsertAnnotation: root.comment, PreviousComment: () => root.stepComment(-1), NextComment: () => root.stepComment(1), InsertObjectStarMath: root.insertFormula, HideDetail: () => grid.fold(true), ShowDetail: () => grid.fold(false) })
    // Where cells are in the view, moving with it.
    function placeOf(cells) {
        root.view.scrollX; root.view.scrollY; root.view.zoom; root.view.contentWidth
        return root.view.cellsToView(cells)
    }
    // As big as they fit: the selected cells, or all there are.
    function fit(selected) {
        root.document.call("calc.extent", { selected: selected }, ([x, y, width, height]) => {
            const cells = Qt.rect(x, y, width, height), place = root.view.cellsToView(cells)
            root.view.zoom = root.view.zoom * Math.min(root.view.width / place.width, root.view.height / place.height) * 0.98
            root.view.showCells(cells)
        })
    }

    // Goes on in the formula that is written, or begins one.
    function insertFunction(name) {
        root.view.forceActiveFocus()
        root.document.type((bar.formula ? "" : "=") + name + "(")
    }

    readonly property var comments: root.document?.comments ?? []
    function comment() { notes.write() }
    function stepComment(by) { notes.step(by) }

    Office.EditorKey {
        action: "sheets.place"
        onTriggered: {
            root.barShown = true
            bar.names.contentItem.forceActiveFocus()
        }
    }
    function goTo(place) { root.document.call("calc.goTo", { text: place }) }

    // Asks for a rule, or for the changes to the one at `place`.
    function askRule(rule, place) {
        const open = cells => ruleDialog.load().ask(rule, place ? { format: place.format, entry: place.entry } : null, cells)
        if (place) open(place.cells)
        else root.document.call("rules.selection", {}, open)
    }
    function giveRule(rule) {
        root.document.call("rules.selection", {}, (cells) => {
            root.document.call("rules.setRule", { rule: rule, cells: cells, title: i18nc("a step of Undo", "Conditional Formatting") }, () => ruleQuery.refresh())
            root.view.forceActiveFocus()
        })
    }
    function removeRule(rule) { root.document.call("rules.removeRule", { format: rule.format, entry: rule.entry, title: i18nc("a step of Undo", "Delete Conditional Formatting") }, () => ruleQuery.refresh()) }
    function clearRules() { root.document.call("rules.clearRules", { title: i18nc("a step of Undo", "Clear Conditional Formatting") }, () => ruleQuery.refresh()) }
    Office.DialogLoader { id: ruleDialog; host: root; sourceComponent: Office.RuleDialog { calc: root } }

    ColumnLayout {
        anchors.fill: parent
        spacing: 0
        Office.FormulaBar {
            id: bar
            visible: root.barShown
            Layout.fillWidth: true
            Layout.margins: Math.round(Kirigami.Units.smallSpacing * 1.5)
            // In line with the commands above.
            Layout.leftMargin: Kirigami.Units.largeSpacing
            Layout.rightMargin: Kirigami.Units.largeSpacing
        }
        Kirigami.Separator { Layout.fillWidth: true; visible: root.barShown }
        Office.EditorPanels {
            id: frame
            Layout.fillWidth: true
            Layout.fillHeight: true
            name: "calc"
            rightPanels: [
                Office.EditorPanel {
                    name: "format"
                    text: i18n("Format")
                    icon: "configure"
                    description: i18n("How the selected cells or objects look")
                    Office.FormatPanel { view: root.view; Office.CalcFormatPanel { anchors.fill: parent; calc: root } }
                },
                Office.EditorPanel {
                    name: "functions"
                    text: i18n("Functions")
                    icon: "insert-math-expression"
                    description: i18n("The functions of formulas")
                    Item {
                        anchors.fill: parent
                        Office.FunctionList {
                            anchors.fill: parent
                            anchors.margins: sideMargin
                            sideMargin: Kirigami.Units.largeSpacing
                            onPicked: (name) => root.insertFunction(name)
                        }
                    }
                },
                Office.EditorPanel {
                    name: "comments"
                    inFooter: false
                    text: i18n("Comments")
                    icon: "edit-comment"
                    description: i18n("The comments of the workbook")
                    Office.CalcCommentsPanel { comments: notes }
                }
            ]
            Office.PageStack {
                id: sheets
                anchors.fill: parent
                focus: true
                clip: true
                currentIndex: 0
                Office.SheetGrid {
                    id: grid
                    focus: true
                    area.leaf: sheets
                    headers: root.modes.headers ?? true
                    Office.PageBreaks { calc: root; parent: grid.view; anchors.fill: parent; visible: root.paged }
                    Office.CellComments { id: notes; calc: root; parent: grid.view; anchors.fill: parent }
                }
            }
        }
    }
}
