// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import org.kde.kirigami as Kirigami
import Office as Office

// The comments of a sheet's cells, which LibreOffice marks in a corner: that of the cell under the pointer comes up beside it, and stays once it is clicked.
Item {
    id: root

    required property Item calc
    readonly property Office.OfficeDocument document: Office.Editing.document
    readonly property Item view: Office.Editing.view
    readonly property alias store: store
    // The one that stays, and the one the pointer is on.
    property string held: ""
    property bool reached: false
    onHeldChanged: root.reached = root.held !== "" && root.threadAt(root.view.cursorCells)?.id === root.held
    property string pointed: ""
    property bool writing: false
    readonly property var shown: root.writing ? null : store.threads.find(thread => thread.id === (root.held || root.pointed)) ?? null
    // From the first sheet to the last, and down each.
    readonly property var ordered: [...store.threads].sort((a, b) => {
        const one = root.cellOf(a), other = root.cellOf(b)
        return a.raw.tab - b.raw.tab || one.y - other.y || one.x - other.x
    })

    Office.CommentThreads { id: store; document: root.document }

    function cellOf(thread) {
        const [left, top, right, bottom] = String(thread?.raw.cellRange ?? "0 0 0 0").split(" ").map(Number)
        return Qt.rect(left, top, right - left + 1, bottom - top + 1)
    }
    function threadAt(cell) {
        return store.threads.find(thread => {
            const at = root.cellOf(thread)
            return Number(thread.raw.tab) === root.document.part && cell.x >= at.x && cell.x < at.x + at.width && cell.y >= at.y && cell.y < at.y + at.height
        }) ?? null
    }
    // Writes one in the cell the cursor is on, or changes the one there.
    function write() {
        const there = root.threadAt(root.view.cursorCells)
        root.view.showCells(root.view.cursorCells)
        root.held = there?.id ?? ""
        root.writing = !there
        if (there) Qt.callLater(() => card.edit())
    }
    function take(thread) {
        const cell = root.cellOf(thread)
        root.writing = false
        root.document.part = Number(thread.raw.tab)
        root.document.call("calc.goTo", { text: root.view.sheet.rangeName(Qt.rect(cell.x, cell.y, 1, 1)) }, () => {
            root.view.showCells(cell)
            root.held = thread.id
        })
    }
    // To the one `by` places after the cursor.
    function step(by) {
        const list = root.ordered, at = root.view.cursorCells, part = root.document.part
        if (!list.length) return
        const after = thread => { const cell = root.cellOf(thread); return Number(thread.raw.tab) - part || cell.y - at.y || cell.x - at.x }
        root.take(by > 0 ? list.find(thread => after(thread) > 0) ?? list[0] : list.filter(thread => after(thread) < 0).pop() ?? list[list.length - 1])
    }

    HoverHandler {
        id: pointer
        // The point says it changed with every frame.
        readonly property point at: point.position
        onAtChanged: looking.restart()
        onHoveredChanged: looking.restart()
    }
    Timer {
        id: looking
        interval: 250
        onTriggered: {
            if (over.hovered) return
            root.pointed = pointer.hovered ? root.threadAt(root.view.cellAt(pointer.at))?.id ?? "" : ""
        }
    }
    Connections {
        target: root.view
        // Another cell than its own, once the cursor is there: it has been read.
        function onPlaced() {
            if (root.threadAt(root.view.cursorCells)?.id === root.held) root.reached = true
            else if (root.reached && root.view.activeFocus) root.held = ""
        }
        function onEscapePressed() { root.held = "" }
        function onActiveFocusChanged() { if (root.view.activeFocus && draft.text === "") root.writing = false }
    }
    Connections {
        target: root.document
        function onPartChanged() { root.pointed = ""; root.writing = false }
    }

    // A corner of each cell that has one, as LibreOffice doesn't draw it on tiles.
    Repeater {
        model: store.threads.filter(thread => Number(thread.raw.tab) === root.document.part)
        Item {
            id: mark
            required property var modelData
            readonly property rect at: root.calc.placeOf(root.cellOf(mark.modelData))
            x: root.view.sheet?.mirrored ? mark.at.x : mark.at.x + mark.at.width - width - 1
            y: mark.at.y
            width: Math.max(0, Math.min(7, mark.at.width, mark.at.height))
            height: width
            clip: true
            Rectangle {
                x: (root.view.sheet?.mirrored ? 0 : mark.width) - width / 2
                y: -height / 2
                width: mark.width * Math.SQRT2
                height: width
                rotation: 45
                antialiasing: true
                color: Kirigami.Theme.negativeTextColor
            }
        }
    }

    // Beside the cell, on the side with room for it.
    component Beside: Item {
        id: beside
        required property rect cell
        readonly property rect at: root.calc.placeOf(beside.cell)
        readonly property real gap: Kirigami.Units.smallSpacing
        readonly property bool after: beside.at.x + beside.at.width + beside.gap + beside.width <= root.width
        width: Math.min(Kirigami.Units.gridUnit * 14, root.width - Kirigami.Units.largeSpacing * 2)
        height: implicitHeight
        x: Math.max(0, beside.after ? beside.at.x + beside.at.width + beside.gap : beside.at.x - beside.gap - beside.width)
        y: Math.max(beside.gap, Math.min(beside.at.y, root.height - beside.height - beside.gap))
    }
    Beside {
        cell: root.cellOf(root.shown)
        visible: opacity > 0
        opacity: root.shown ? 1 : 0
        implicitHeight: card.implicitHeight
        Behavior on opacity { NumberAnimation { duration: Kirigami.Units.shortDuration } }
        HoverHandler { id: over; onHoveredChanged: looking.restart() }
        Office.CommentCard {
            id: card
            // The last one, while it goes.
            property var last: ({ id: "", author: "", time: new Date(NaN), text: "", resolved: false, raw: {}, replies: [] })
            Connections { target: root; function onShownChanged() { if (root.shown) card.last = root.shown } }
            width: parent.width
            thread: card.last
            comments: store
            current: root.held !== ""
            onTaken: root.held = card.thread.id
        }
    }
    Beside {
        cell: root.view.cursorCells
        visible: root.writing
        implicitHeight: writer.implicitHeight
        onVisibleChanged: if (visible) draft.take()
        Pane {
            id: writer
            width: parent.width
            padding: Kirigami.Units.largeSpacing
            background: Office.FloatingSurface { border.color: Kirigami.Theme.highlightColor }
            contentItem: Office.CommentField {
                id: draft
                placeholderText: i18n("Comment")
                function done() { root.writing = false; clear(); root.view.forceActiveFocus() }
                onGiven: (text) => { if (text !== "") store.add(text); done() }
                onGivenUp: done()
            }
        }
    }
}
