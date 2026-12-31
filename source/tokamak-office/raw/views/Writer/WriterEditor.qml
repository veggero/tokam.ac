// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtCore
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import Office as Office

// A text: its outline, its pages with the ruler over them and the comments
// beside them, its styles and paragraph.
FocusScope {
    id: root

    readonly property Office.OfficeDocument document: Office.Editing.document
    readonly property alias view: area.view
    readonly property alias area: area
    readonly property alias panels: frame

    // The paragraph the caret is in, and its page.
    readonly property var place: placeQuery.value ?? {}
    readonly property var page: root.place.page ?? {}
    readonly property string language: {
        const locale = root.place.locale
        return !locale ? "" : locale.Country ? locale.Language + "-" + locale.Country : locale.Language
    }
    readonly property var languages: languageQuery.value ?? []
    readonly property int changes: changeQuery.value ?? 0
    readonly property var viewOptions: optionQuery.value ?? {}
    readonly property int comments: threads.count

    Office.OfficeQuery { id: placeQuery; document: root.document; script: "writer.paragraph" }
    Office.OfficeQuery { id: languageQuery; document: root.document; script: "writer.languages"; follows: Office.OfficeQuery.Nothing }
    Office.OfficeQuery { id: optionQuery; document: root.document; script: "writer.viewOptions"; follows: Office.OfficeQuery.Nothing }
    Office.OfficeQuery { id: changeQuery; document: root.document; script: "writer.changes"; follows: Office.OfficeQuery.Content }
    function refresh() { placeQuery.refresh() }

    // Sets LibreOffice's properties of the paragraph; what is shown changes at once.
    function setParagraph(values, title) {
        const names = { ParaTopMargin: "above", ParaBottomMargin: "below", ParaLeftMargin: "left", ParaRightMargin: "right", ParaFirstLineIndent: "firstLine", ParaLineSpacing: "line",
            ParaIsHyphenation: "hyphenate", ParaKeepTogether: "keepWithNext", ParaOrphans: "orphans", ParaWidows: "widows", ParaTabStops: "tabs" }
        const expected = {}
        for (const name in values) if (names[name]) expected[names[name]] = values[name]
        placeQuery.expect(expected)
        root.document.call("writer.setParagraph", { values: values, title: title }, () => placeQuery.refresh())
    }
    function setPage(values, title, columns) {
        const names = { LeftMargin: "left", RightMargin: "right", TopMargin: "top", BottomMargin: "bottom", Width: "width", Height: "height", IsLandscape: "landscape", HeaderIsOn: "header", FooterIsOn: "footer" }
        const page = Object.assign({}, root.page)
        for (const name in values) page[names[name]] = values[name]
        if (columns) page.columns = columns.count
        placeQuery.expect({ page: page })
        root.document.call("writer.setPage", { values: values, title: title, columns: columns }, () => placeQuery.refresh())
    }
    function setViewOption(option, on, done) {
        const values = {}
        values[option] = on
        optionQuery.expect(values)
        if (values.pageless) root.wrapped = root.lineWidth
        root.document.call("writer.setViewOptions", { values: values, width: values.pageless ? root.lineWidth : 0 }, () => { optionQuery.refresh(); if ("pageless" in values) moved.restart(); done?.() })
    }

    Settings {
        id: kept
        category: "Writer"
        property bool ruler: true
        property bool comments: true
    }
    property alias rulerShown: kept.ruler

    readonly property var views: [
        { text: i18nc("@option:radio how pages are shown", "Single Page"), icon: "view-pages-single" },
        { text: i18nc("@option:radio how pages are shown", "Facing Pages"), icon: "view-pages-facing" },
        { text: i18nc("@option:radio how pages are shown", "No Pages"), icon: "text-wrap", tip: i18n("The text fills the window, with no pages") }
    ]
    readonly property int currentView: root.viewOptions.pageless ? 2 : area.view.layout === Office.DocumentView.FacingPages ? 1 : 0
    // Without pages the lines go from one side of the view to the other.
    readonly property int lineWidth: Math.max(240, (area.view.width - 2 * area.margin) / (area.view.fit === Office.DocumentView.NoFit ? area.view.zoom : 1))
    property int wrapped: 0
    readonly property bool wraps: !!root.viewOptions.pageless && root.wrapped !== root.lineWidth
    onWrapsChanged: wrapping.restart()
    onLineWidthChanged: wrapping.restart()
    Timer {
        id: wrapping
        interval: 200
        onTriggered: {
            if (!root.wraps) return
            root.wrapped = root.lineWidth
            root.document.call("writer.setViewOptions", { width: root.lineWidth }, () => moved.restart())
        }
    }
    // LibreOffice moves the headings and the comments with the lines a little after, and says nothing.
    Timer { id: moved; interval: 800; onTriggered: { root.document.contentChanged(); root.document.readComments() } }
    function pickView(index) {
        if (index === root.currentView) return
        area.change(index > root.currentView, done => {
            area.view.layout = index === 1 ? Office.DocumentView.FacingPages : Office.DocumentView.SinglePage
            if ((index === 2) !== !!root.viewOptions.pageless) root.setViewOption("pageless", index === 2, done)
            else done()
        })
    }

    readonly property var own: ({ InsertAnnotation: root.comment, PreviousComment: () => root.stepComment(-1), NextComment: () => root.stepComment(1), InsertObjectStarMath: root.insertFormula,
        ChangePicture: () => Office.Editing.editor.pictures.replace(), ChapterNumberingDialog: () => numbering.load().ask() })
    Office.DialogLoader {
        id: numbering
        host: root
        sourceComponent: Office.HeadingNumbering { document: root.document; transientParent: root.Window.window }
    }

    // Writes a comment on what is selected.
    function comment() {
        kept.comments = true
        threads.write()
    }
    function stepComment(by) { kept.comments = true; threads.step(by) }
    property bool formulaAsked: false
    function insertFormula() {
        root.formulaAsked = true
        root.document.call("writer.insertFormula", { text: "{a} over {b}" })
    }

    // What is selected, by LibreOffice's name for it.
    readonly property string context: root.document?.context ?? ""
    onContextChanged: if (root.context === "Math" || root.context === "OLE") formulaQuery.refresh()
    Office.OfficeQuery { id: held; document: root.document; script: "objects.kind"; active: root.context === "OLE" }
    readonly property string holds: root.view.object.rect === undefined ? "" : root.context === "OLE" && held.value === "chart" ? "Chart" : root.context
    Office.OfficeQuery { id: formulaQuery; document: root.document; script: "writer.readFormula"; active: root.view.object.rect !== undefined }

    readonly property var tabs: [
        { id: "home", text: i18nc("@title:tab", "Home"), row: homeRow },
        { id: "insert", text: i18nc("@title:tab", "Insert"), row: insertRow },
        { id: "layout", text: i18nc("@title:tab", "Layout"), row: layoutRow },
        { id: "references", text: i18nc("@title:tab", "References"), row: referencesRow },
        { id: "review", text: i18nc("@title:tab", "Review"), row: reviewRow },
        { id: "view", text: i18nc("@title:tab", "View"), row: viewRow },
        { id: "tools", text: i18nc("@title:tab", "Tools"), row: toolsRow }
    ]
    readonly property var contextTabs: {
        const selected = root.view.object.rect !== undefined
        if (selected && formulaQuery.value) return [{ id: "formula", text: i18nc("@title:tab", "Formula"), row: formulaRow }]
        if (root.context === "Table") return [{ id: "table", text: i18nc("@title:tab", "Table"), row: tableRow }]
        switch (root.holds) {
        case "Chart": return [{ id: "chart", text: i18nc("@title:tab", "Chart"), row: chartRow }]
        case "Graphic": return [{ id: "picture", text: i18nc("@title:tab", "Picture"), row: imageRow }]
        case "Draw":
        case "DrawText":
        case "DrawLine":
        case "DrawFontwork":
        case "MultiObject":
        case "Frame":
        case "OLE":
        case "Media": return [{ id: "shape", text: root.context === "Frame" ? i18nc("@title:tab", "Frame") : root.context === "OLE" ? i18nc("@title:tab", "Object") : i18nc("@title:tab", "Shape"), row: shapeRow }]
        }
        return []
    }
    // A formula just put in is written at once.
    onContextTabsChanged: if (root.formulaAsked && root.contextTabs.some(tab => tab.id === "formula")) Qt.callLater(() => Office.Editing.editor.pickTab("formula"))
    Component { id: homeRow; Office.WriterHomeRow {} }
    Component { id: insertRow; Office.WriterInsertRow { writer: root } }
    Component { id: layoutRow; Office.WriterLayoutRow { writer: root } }
    Component { id: referencesRow; Office.WriterReferencesRow { writer: root } }
    Component { id: reviewRow; Office.WriterReviewRow { writer: root } }
    Component { id: viewRow; Office.WriterViewRow { writer: root } }
    Component { id: toolsRow; Office.WriterToolsRow {} }
    Component { id: tableRow; Office.TableRow {} }
    Component { id: imageRow; Office.ImageRow {} }
    Component { id: shapeRow; Office.ShapeRow {} }
    Component { id: chartRow; Office.ChartRow {} }
    Component { id: formulaRow; Office.FormulaRow { editor: root } }

    readonly property Component trailing: Component {
        Office.ToggleButton {
            text: i18n("Comments")
            icon.name: "edit-comment"
            on: kept.comments
            onClicked: kept.comments = !kept.comments
            ToolTip.text: root.comments > 0 ? i18np("%1 comment beside the text", "%1 comments beside the text", root.comments) : i18n("The comments beside the text")
        }
    }

    readonly property Component footer: Component {
        Office.EditorFooter {
            Office.FooterStatus {
                text: root.viewOptions.pageless || root.document.pages.length === 0 ? "" : i18n("Page <b>%1</b> of %2", root.view.page + 1, root.document.pages.length)
                clickable: true
                onClicked: root.document.run("GotoPage")
                tip: i18n("Go to Page")
            }
            Office.FooterStatus {
                Office.OfficeCommand { id: words; document: root.document; name: "StateWordCount" }
                // "1,234 words, 6,789 characters", of which the words.
                text: String(words.value ?? "").split(", ")[0].replace(/\d[\d.,  ’]*/, number => "<b>" + number + "</b>")
                tip: String(words.value ?? "")
                clickable: true
                onClicked: root.document.run("WordCountDialog")
            }
            Office.FooterStatus {
                text: root.changes > 0 ? i18np("<b>%1</b> change", "<b>%1</b> changes", root.changes) : ""
                clickable: true
                onClicked: root.document.run("AcceptTrackedChanges")
                tip: i18n("Manage Changes")
            }
            Office.FooterStatus {
                Office.OfficeCommand { id: insertMode; document: root.document; name: "InsertMode" }
                text: String(insertMode.value) === "false" ? i18nc("typing replaces what is after the caret", "Overwriting") : ""
                clickable: true
                onClicked: root.document.run("InsertMode")
            }
            views: root.views
            currentView: root.currentView
            onViewPicked: (index) => root.pickView(index)
        }
    }

    Office.EditorPanels {
        id: frame
        anchors.fill: parent
        name: "writer"
        leftPanels: [
            Office.EditorPanel {
                name: "outline"
                text: i18n("Outline")
                icon: "view-list-tree"
                description: i18n("The headings of the document, and finding in it")
                Office.WriterOutlinePanel { writer: root }
            }
        ]
        rightPanels: [
            Office.EditorPanel {
                name: "format"
                text: i18n("Format")
                icon: "configure"
                description: i18n("The styles, and the paragraph at the caret, or the objects selected")
                Office.FormatPanel {
                    view: root.view
                    Office.WriterFormatPanel { anchors.fill: parent; writer: root }
                }
            }
        ]

        ColumnLayout {
            anchors.fill: parent
            spacing: 0
            Office.WriterRuler {
                id: ruler
                Layout.fillWidth: true
                writer: root
                visible: kept.ruler && !root.viewOptions.pageless && root.page.width !== undefined
            }
            Office.DocumentArea {
                id: area
                Layout.fillWidth: true
                Layout.fillHeight: true
                focus: true
                margin: Kirigami.Units.gridUnit
                pageless: !!root.viewOptions.pageless
                Component.onCompleted: view.fit = Office.DocumentView.Automatic
                Binding { area.view.opensObject: root.holds === "Chart" }
                Connections { target: area.view; function onObjectOpened() { Office.Editing.editor.editChart() } }
                besideWidth: threads.wanted ? Math.round(Math.min(Kirigami.Units.gridUnit * 11.5, width * 0.4)) : 0
                Behavior on besideWidth { NumberAnimation { duration: Kirigami.Units.longDuration; easing.type: Easing.OutCubic } }

                Office.CommentMarks { anchors.fill: parent; column: threads; visible: kept.comments }
                // Where what is dragged on the ruler will be.
                Rectangle {
                    visible: ruler.guide >= 0
                    x: Math.round(ruler.guide)
                    width: 1
                    height: parent.height
                    color: Kirigami.Theme.highlightColor
                }

                beside: Office.CommentsColumn {
                    id: threads
                    // In a narrow window only with one picked, or they would leave no room for the page.
                    readonly property bool wanted: kept.comments && (writing || count > 0 && (area.width > Kirigami.Units.gridUnit * 32 || !!current))
                    anchors.fill: parent
                    view: area.view
                }
            }
        }
    }
}
