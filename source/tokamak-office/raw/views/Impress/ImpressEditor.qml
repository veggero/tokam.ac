// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtCore
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import Office as Office

// A presentation: its slides, the one edited with its notes under it and the comments beside it, and
// what the slide or the objects selected look like; or its outline, its notes pages, or all the slides at once.
FocusScope {
    id: root

    readonly property Office.OfficeDocument document: Office.Editing.document
    readonly property alias view: area.view
    readonly property alias area: area
    readonly property alias panels: frame
    readonly property alias previewer: previewer
    readonly property alias presenter: presenter
    readonly property string tab: Office.Editing.editor?.currentTab ?? ""

    readonly property Office.Slides slides: Office.Slides { document: root.document }
    // By their numbers from 0.
    readonly property var selectedSlides: root.slides.picked
    readonly property Office.SlideTransitions transitions: Office.SlideTransitions {
        document: root.document
        slides: root.selectedSlides
        active: (root.tab === "transitions" || frame.shows("format")) && !root.slides.masters
        onPlay: previewer.playTransition(root.document.part)
    }
    readonly property Office.SlideAnimations animations: Office.SlideAnimations {
        document: root.document
        active: (root.tab === "animations" || frame.shows("animations")) && !root.slides.masters
        onPlay: (effects) => previewer.playAnimations(root.document.part, effects?.map(effect => effect.node))
    }

    Settings {
        id: kept
        category: "Impress"
        property bool notes: true
        property bool comments: true
    }
    property alias notesShown: kept.notes

    readonly property var views: [
        { text: i18nc("@option:radio how a presentation is seen", "Slide"), icon: "view-presentation", tip: i18n("One slide at a time") },
        { text: i18nc("@option:radio how a presentation is seen", "Outline"), icon: "view-list-text", tip: i18n("The words of all the slides") },
        { text: i18nc("@option:radio how a presentation is seen", "Notes"), icon: "view-pim-notes", tip: i18n("The pages printed for the speaker, a slide with its notes on each") },
        { text: i18nc("@option:radio how a presentation is seen", "Overview"), icon: "view-grid", tip: i18n("All the slides at once") }
    ]
    property int currentView: 0
    // What the keys go to: the document, or the view in its place.
    readonly property Item focusTarget: outline.item ?? overview.item ?? area.view
    function pickView(index) {
        if (root.slides.masters && index !== 0) root.editMasters(false)
        const forward = index > root.currentView, page = index === 1 ? outline : index === 3 ? overview : slide
        if (page !== slide) ways.show(page, index)
        else if (page !== ways.page) {
            root.showPages(index === 2)
            ways.show(page, index, false, area.whenDrawn)
        } else if (index !== root.currentView) area.change(forward, done => { root.showPages(index === 2); done() })
        root.currentView = index
        Qt.callLater(() => Office.Editing.editor.focusDocument())
    }
    // The pages of the notes in the place of the slides.
    property bool notesPages: false
    function showPages(on) {
        if (on) root.document.call("impress.openNotes", {})
        root.document.partMode = on ? 1 : 0
        notes.atOnce(() => root.notesPages = on)
    }
    function enter() { root.pickView(root.currentView === 2 ? 2 : 0) }
    function editMasters(on) {
        if (on && root.currentView !== 0) root.pickView(0)
        root.document.run(on ? "SlideMasterPage" : "CloseMasterView")
        if (on) Office.Editing.editor.pickTab("design")
    }

    // --- Comments: those of the slide edited are beside it ---

    readonly property int comments: threads.threads.threads.length
    Office.OfficeQuery { id: commentQuery; document: root.document; script: "impress.comments"; follows: Office.OfficeQuery.Content; onValueChanged: root.document.readComments() }
    readonly property var commentSlides: (commentQuery.value ?? []).map(one => one.slide)
    // Undo and Redo. LibreOffice says nothing of the comments that come and go with them, and in a text being written
    // it does nothing once that has no more of its own: then they go on in the document.
    function back(command) {
        going.stop()
        going.drawn = false
        root.document.call("impress.back", { command: command, writing: root.view.caretVisible }, before => {
            commentQuery.refresh()
            going.given = { command: command, before: before }
            if (before) going.start()
        })
    }
    Timer {
        id: going
        property var given
        property bool drawn: false
        interval: 150
        onTriggered: if (!going.drawn) root.document.call("impress.goOnBack", going.given, () => commentQuery.refresh())
    }
    Connections { target: root.document; function onContentChanged() { going.drawn = true } }
    function comment() {
        if (root.currentView !== 0) root.pickView(0)
        kept.comments = true
        threads.write()
    }
    // To the comment `by` places on from the current one, or from the slide edited, over the slides.
    function stepComment(by) {
        const all = threads.threads.threads, held = all.findIndex(thread => thread.id === threads.current && root.commentSlides[all.indexOf(thread)] === root.document.part)
        const next = held >= 0 ? (held + by + all.length) % all.length
            : by > 0 ? Math.max(0, root.commentSlides.findIndex(slide => slide >= root.document.part)) : root.commentSlides.filter(slide => slide <= root.document.part).length - 1
        const thread = all[next] ?? all[all.length - 1]
        if (!thread) return
        if (root.currentView !== 0) root.pickView(0)
        kept.comments = true
        root.slides.pick(root.commentSlides[all.indexOf(thread)])
        threads.take(thread)
    }

    // --- What is selected, and its tab ---

    // By LibreOffice's name for it.
    readonly property string context: root.document?.context ?? ""
    readonly property var tabs: root.slides.masters ? root.allTabs.filter(tab => !["transitions", "animations", "presentation"].includes(tab.id)) : root.allTabs
    readonly property var allTabs: [
        { id: "home", text: i18nc("@title:tab", "Home"), row: homeRow },
        { id: "insert", text: i18nc("@title:tab", "Insert"), row: insertRow },
        { id: "design", text: i18nc("@title:tab what all the slides look like", "Design"), row: designRow },
        { id: "transitions", text: i18nc("@title:tab", "Transitions"), row: transitionsRow },
        { id: "animations", text: i18nc("@title:tab", "Animations"), row: animationsRow },
        { id: "presentation", text: i18nc("@title:tab", "Presentation"), row: presentationRow },
        { id: "review", text: i18nc("@title:tab", "Review"), row: reviewRow },
        { id: "view", text: i18nc("@title:tab", "View"), row: viewRow }
    ]
    // LibreOffice says the same of a text in a table as in a shape.
    Office.OfficeQuery { id: held; document: root.document; script: "objects.kind"; active: !["", "DrawPage"].includes(root.context) }
    readonly property bool writing: ["DrawText", "TextObject"].includes(root.context)
    readonly property bool holding: root.view.object.rect !== undefined || root.writing || root.context === "Table"
    readonly property string holds: !root.holding ? "" : ({ formula: "Formula", chart: "Chart", table: "Table" })[held.value] ?? root.context
    readonly property var contextTabs: {
        switch (root.holds) {
        case "": return []
        case "Formula": return [{ id: "formula", text: i18nc("@title:tab", "Formula"), row: formulaRow }]
        case "Table": return [{ id: "table", text: i18nc("@title:tab", "Table"), row: tableRow }]
        case "Graphic": return [{ id: "picture", text: i18nc("@title:tab", "Picture"), row: imageRow }]
        case "Media": return [{ id: "media", text: i18nc("@title:tab a video or a sound", "Media"), row: mediaRow }]
        case "Chart": return [{ id: "chart", text: i18nc("@title:tab", "Chart"), row: chartRow }]
        case "OLE": return [{ id: "object", text: i18nc("@title:tab", "Object"), row: objectRow }]
        }
        return [{ id: "shape", text: i18nc("@title:tab", "Shape"), row: shapeRow }]
    }
    // A formula just put in is written at once.
    property bool formulaAsked: false
    function place(command, title, given, at) { root.document.call("objects.insert", { command, given, title, at: at ? { x: at.x, y: at.y } : null }) }
    function insertFormula() {
        root.formulaAsked = true
        root.document.call("math.insertFormula", { text: "{a} over {b}", title: i18nc("@action:undo", "Insert Formula") })
    }
    function openObject() {
        if (root.holds === "Chart") return Office.Editing.editor.editChart()
        root.formulaAsked = true
        Office.Editing.editor.pickTab("formula")
    }
    onHoldsChanged: if (root.formulaAsked && root.holds === "Formula") Qt.callLater(() => Office.Editing.editor.pickTab("formula"))
    Component { id: formulaRow; Office.FormulaRow { editor: root; script: "math" } }
    Component { id: homeRow; Office.ImpressHomeRow { impress: root } }
    Component { id: insertRow; Office.ImpressInsertRow { impress: root } }
    Component { id: designRow; Office.ImpressDesignRow { impress: root } }
    Component { id: transitionsRow; Office.TransitionsRow {} }
    Component { id: animationsRow; Office.AnimationsRow {} }
    Component { id: presentationRow; Office.PresentationRow {} }
    Component { id: reviewRow; Office.ImpressReviewRow { impress: root } }
    Component { id: viewRow; Office.ImpressViewRow { impress: root } }
    Component { id: shapeRow; Office.ShapeRow {} }
    Component { id: imageRow; Office.ImageRow {} }
    Component { id: tableRow; Office.TableRow {} }
    Component { id: mediaRow; Office.MediaRow {} }
    Component { id: chartRow; Office.ChartRow {} }
    Component { id: objectRow; Office.ObjectRow {} }
    // What the window does itself of LibreOffice's commands.
    readonly property var own: ({
        Undo: () => root.back("Undo"),
        Redo: () => root.back("Redo"),
        InsertAnnotation: root.comment,
        PreviousAnnotation: () => root.stepComment(-1),
        NextAnnotation: () => root.stepComment(1),
        InsertObjectChart: () => root.document.call("objects.insert", { command: "InsertObjectChart", title: i18nc("@action:undo", "Insert Chart") }),
        // Without a file there is one to choose first.
        InsertGraphic: (given, at) => given?.FileName ? root.place("InsertGraphic", i18nc("@action:undo", "Insert Picture"), given, at) : Office.Editing.editor.pictures.insert(),
        InsertAVMedia: (given) => given?.URL ? root.place("InsertAVMedia", i18nc("@action:undo", "Insert Media"), given) : root.document.run("InsertAVMedia"),
        InsertObjectStarMath: root.insertFormula,
        InsertPage: () => root.slides.add(),
        InsertMasterPage: () => root.slides.add(),
        DuplicatePage: root.slides.duplicate,
        DeletePage: root.slides.remove,
        DeleteMasterPage: root.slides.remove,
        SlideMasterPage: () => root.editMasters(true),
        CloseMasterView: () => root.editMasters(false)
    })

    readonly property Component trailing: Component {
        Row {
            id: end
            property int display: AbstractButton.TextBesideIcon
            spacing: Kirigami.Units.smallSpacing
            Office.ToggleButton {
                height: parent.height
                display: end.display
                text: i18n("Comments")
                icon.name: "edit-comment"
                on: kept.comments
                onClicked: kept.comments = !kept.comments
                ToolTip.text: root.comments > 0 ? i18np("%1 comment beside the slides", "%1 comments beside the slides", root.comments) : i18n("The comments beside the slide")
            }
            Office.PresentButton { display: end.display }
        }
    }

    readonly property Component footer: Component {
        Office.EditorFooter {
            id: footer
            leading: Office.FooterTabs {
                Layout.fillHeight: true
                // Under the slide are its notes, a panel.
                Kirigami.Theme.colorSet: root.currentView === 0 ? Kirigami.Theme.Window : Kirigami.Theme.Button
                model: root.views
                compact: footer.compact
                current: root.currentView
                onActivated: (index) => root.pickView(index)
            }
            zooms: ways.page === slide
            Office.FooterStatus {
                text: root.slides.picked.length > 1 ? i18np("<b>%1</b> slide selected", "<b>%1</b> slides selected", root.slides.picked.length) : ""
            }
            Office.FooterStatus {
                text: root.slides.masters ? i18n("Master <b>%1</b> of %2", root.slides.current + 1, root.slides.count) : i18n("Slide <b>%1</b> of %2", root.slides.current + 1, root.slides.count)
            }
            Office.FooterStatus {
                text: root.slides.ratioText
                clickable: true
                onClicked: sizes.above(this)
                tip: i18n("How large the slides are")
                Office.MenuLoader { id: sizes; sourceComponent: Office.SlideSizeMenu { slides: root.slides } }
            }
        }
    }

    Shortcut { sequence: "Ctrl+Alt+C"; onActivated: root.comment() }

    Office.Presenter { id: presenter }

    Office.EditorPanels {
        id: frame
        anchors.fill: parent
        name: "impress"
        leftSize: Kirigami.Units.gridUnit * 12.5
        leftPanels: [
            Office.EditorPanel {
                name: "slides"
                text: i18n("Slides")
                icon: "view-list-icons"
                description: i18n("The slides, to pick, to add and to put in order")
                Office.SlideList { slides: root.slides; onEntered: { root.enter(); area.view.forceActiveFocus() } }
            }
        ]
        rightPanels: [
            Office.EditorPanel {
                name: "format"
                text: i18n("Format")
                icon: "configure"
                description: i18n("What the slide or the object selected looks like")
                Office.FormatPanel {
                    view: root.view
                    Office.SlideSettings { anchors.fill: parent; slides: root.slides }
                }
            },
            Office.EditorPanel {
                name: "animations"
                text: i18n("Animations")
                icon: "media-playback-start"
                description: i18n("What moves on the slide, in order")
                Office.AnimationsPanel {}
            }
        ]

        Office.PageStack {
            id: ways
            anchors.fill: parent
            clip: true
            focus: true
            currentIndex: 0

            SplitView {
                id: slide
                orientation: Qt.Vertical
                handle: Office.SplitLine {}
                // The other views are of the slides.
                onVisibleChanged: if (!visible && root.notesPages && root.currentView !== 2) root.showPages(false)

                Office.DocumentArea {
                    id: area
                    SplitView.fillHeight: true
                    SplitView.minimumHeight: Kirigami.Units.gridUnit * 8
                    leaf: ways
                    margin: Kirigami.Units.gridUnit
                    focus: visible
                    Component.onCompleted: view.fit = Office.DocumentView.FitPage
                    Binding { area.view.opensObject: ["Chart", "Formula"].includes(root.holds) }
                    Connections { target: area.view; function onObjectOpened() { root.openObject() } }
                    besideWidth: threads.wanted ? Math.round(Math.min(Kirigami.Units.gridUnit * 11.5, width * 0.4)) : 0
                    Behavior on besideWidth { NumberAnimation { duration: Kirigami.Units.longDuration; easing.type: Easing.OutCubic } }

                    Office.SlideCommentMarks { anchors.fill: parent; column: threads; visible: threads.wanted }
                    Loader {
                        active: root.tab === "animations" && !root.notesPages
                        visible: !previewer.playing
                        anchors.fill: parent
                        sourceComponent: Office.AnimationMarks { view: area.view; animations: root.animations }
                    }
                    Office.SlidePreviewer { id: previewer; anchors.fill: parent }

                    beside: Office.CommentsColumn {
                        id: threads
                        readonly property bool wanted: kept.comments && !root.notesPages && !root.slides.masters && (count > 0 || writing)
                        anchors.fill: parent
                        view: area.view
                        shown: threads.threads.threads.filter((thread, i) => root.commentSlides[i] === root.slides.current)
                    }
                }

                Office.SlidingPane {
                    id: notes
                    name: "impress.notesSize"
                    edge: Qt.BottomEdge
                    open: kept.notes && !root.notesPages && !root.slides.masters
                    defaultSize: Kirigami.Units.gridUnit * 7
                    minimumSize: Kirigami.Units.gridUnit * 4
                    maximumSize: slide.height - Kirigami.Units.gridUnit * 8
                    Office.NotesPane { anchors.fill: parent; slides: root.slides }
                }
            }
            // There while they show, and on their way out.
            Loader {
                id: outline
                active: root.currentView === 1 || visible
                focus: active
                sourceComponent: Office.SlideOutline { slides: root.slides; focus: true }
            }
            Loader {
                id: overview
                active: root.currentView === 3 || visible
                focus: active
                sourceComponent: Office.SlideOverview { slides: root.slides; focus: true; onEntered: root.pickView(0) }
            }
        }
    }
}
