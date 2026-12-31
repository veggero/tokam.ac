// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import Office as Office

// The keys that work in every kind of document, on the editor they are given.
Item {
    id: root

    required property Item editor
    readonly property Office.OfficeDocument document: root.editor.document
    readonly property Item view: root.editor.view
    readonly property Item panels: root.editor.kindEditor?.panels ?? null
    // The panel closed last on each side, which its key brings back.
    property string lastLeft: ""
    property string lastRight: ""
    function toggle(side, first) {
        const shown = root.panels["shown" + side]
        if (shown !== "") root["last" + side] = shown
        root.panels.toggle(shown || root["last" + side] || first.name)
    }

    enabled: !!root.view

    component Command: Office.EditorKey {
        property string command
        onTriggered: root.editor.run(command)
    }
    Command { action: "edit.undo"; command: "Undo"; repeats: true }
    Command { action: "edit.redo"; command: "Redo"; repeats: true }
    Command { action: "edit.cut"; command: "Cut" }
    Command { action: "edit.copy"; command: "Copy" }
    Command { action: "edit.paste"; command: "Paste"; repeats: true }
    Command { action: "edit.pasteText"; command: "PasteUnformatted"; repeats: true }
    Office.EditorKey { action: "edit.comment"; onTriggered: root.editor.kindEditor.comment ? root.editor.kindEditor.comment() : root.document.run("InsertAnnotation") }

    Office.EditorKey { action: "edit.find"; onTriggered: root.editor.find() }
    Office.EditorKey { action: "edit.findNext"; repeats: true; onTriggered: root.editor.findNext(false) }
    Office.EditorKey { action: "edit.findPrevious"; repeats: true; onTriggered: root.editor.findNext(true) }
    Command { action: "edit.replace"; command: "SearchDialog" }

    Office.EditorKey { action: "view.nextPart"; onTriggered: root.editor.goToPart(1) }
    Office.EditorKey { action: "view.previousPart"; onTriggered: root.editor.goToPart(-1) }
    Office.EditorKey { action: "view.sidePanel"; enabled: !!root.panels?.rightPanels.length; onTriggered: root.toggle("Right", root.panels.rightPanels[0]) }
    Office.EditorKey { action: "view.navigator"; enabled: !!root.panels?.leftPanels.length; onTriggered: root.toggle("Left", root.panels.leftPanels[0]) }
    Office.EditorKey { action: "view.commands"; onTriggered: root.editor.header.commandsShown = !root.editor.header.commandsShown }

    Office.ZoomSteps { id: zoom; view: root.view }
    Office.EditorKey { action: "zoom.fit"; onTriggered: root.view.fit = Office.DocumentView.Automatic }
    Office.EditorKey { action: "zoom.actual"; onTriggered: zoom.set(1) }
    Office.EditorKey { action: "zoom.in"; repeats: true; onTriggered: zoom.step(true) }
    Office.EditorKey { action: "zoom.out"; repeats: true; onTriggered: zoom.step(false) }
}
