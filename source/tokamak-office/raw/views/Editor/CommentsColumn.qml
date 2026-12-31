// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import org.kde.kirigami as Kirigami
import Office as Office

// The comments beside a text, each level with the words it is about, pushed
// down where they would overlap. The current one is at its place, the ones
// before it pushed up instead.
Item {
    id: column

    property Office.OfficeDocument document: Office.Editing.document
    property Item view: Office.Editing.view
    property string current: ""
    property bool writing: false
    readonly property alias threads: store
    // The ones shown here, of all there are.
    property var shown: store.threads
    readonly property int count: column.shown.length
    clip: true

    Office.CommentThreads { id: store; document: column.document }

    // Writes a new one, at the caret or on what is selected.
    function write() { column.current = ""; column.writing = true; column.place() }
    // To the comment `by` places after the current one, or after the caret.
    function step(by) {
        const at = thread => column.placeOf(thread)
        const list = [...column.shown].sort((a, b) => at(a)[1] - at(b)[1] || at(a)[0] - at(b)[0])
        if (!list.length) return
        const held = list.findIndex(thread => thread.id === column.current)
        const next = held >= 0 ? list[(held + by + list.length) % list.length]
            : by > 0 ? list.find(thread => at(thread)[1] > column.view.caretPlace.y) ?? list[0]
            : list.filter(thread => at(thread)[1] < column.view.caretPlace.y).pop() ?? list[list.length - 1]
        column.take(next)
    }
    function take(thread) {
        column.current = thread.id
        column.place()
        const at = column.placeOf(thread)
        // With some of the text around it, and the whole comment.
        if (at.length >= 4) column.view.show(Qt.rect(at[0], at[1] - 1440, at[2], at[3] + 2880))
    }
    function numbers(text) { return String(text ?? "").split(/[,; ]+/).filter(n => n !== "").map(Number) }
    // Where the words of a thread are in the document, or its mark on a slide: x, y, width and height in twips.
    function placeOf(thread) { return column.numbers(thread.raw.anchorPos ?? thread.raw.rectangle) }
    // Where in the view that is.
    function anchor(thread) {
        const at = column.placeOf(thread)
        const scroll = column.view.scrollY
        return at.length < 4 ? 0 : column.view.toView(Qt.rect(at[0], at[1], at[2], at[3])).y
    }
    function place() { placing.restart() }
    Timer { id: placing; interval: 0; onTriggered: column.layOut() }
    Connections {
        target: column.view
        function onScrolled() { column.layOut() }
        function onZoomChanged() { column.place() }
        // Nothing written, and back to the text: there is none.
        function onActiveFocusChanged() { if (column.view.activeFocus && draftField.text === "") column.writing = false }
    }
    onHeightChanged: column.place()

    function layOut() {
        const gap = Kirigami.Units.smallSpacing * 2
        const cards = []
        for (let i = 0; i < repeater.count; ++i) {
            const item = repeater.itemAt(i)
            if (item) cards.push({ item: item, want: column.anchor(item.thread), height: item.implicitHeight, id: item.thread.id })
        }
        if (column.writing) cards.push({ item: draft, want: column.view.caret.y, height: draft.implicitHeight, id: "" })
        cards.sort((a, b) => a.want - b.want)
        const held = Math.max(0, cards.findIndex(c => c.id === column.current && (c.item === draft || column.current !== "")))
        let y = cards[held]?.want ?? 0
        for (let i = held; i < cards.length; ++i) {
            const at = Math.max(cards[i].want, i === held ? -Infinity : y)
            cards[i].item.y = at
            y = at + cards[i].height + gap
        }
        y = cards[held]?.item.y ?? 0
        for (let i = held - 1; i >= 0; --i) {
            const at = Math.min(cards[i].want, y - cards[i].height - gap)
            cards[i].item.y = at
            y = at
        }
    }

    Repeater {
        id: repeater
        model: column.shown
        onItemAdded: column.place()
        onItemRemoved: column.place()
        Office.CommentCard {
            required property var modelData
            thread: modelData
            comments: store
            width: column.width - Kirigami.Units.largeSpacing
            current: column.current === modelData.id
            onImplicitHeightChanged: column.place()
            onTaken: column.take(modelData)
        }
    }

    Pane {
        id: draft
        visible: column.writing
        width: column.width - Kirigami.Units.largeSpacing
        onImplicitHeightChanged: column.place()
        onVisibleChanged: if (visible) draftField.take()
        padding: Kirigami.Units.largeSpacing
        background: Office.FloatingSurface { border.color: Kirigami.Theme.highlightColor }
        contentItem: Office.CommentField {
            id: draftField
            placeholderText: i18n("Comment")
            function done() { column.writing = false; clear(); column.view.forceActiveFocus() }
            onGiven: (text) => { if (text !== "") store.add(text); done() }
            onGivenUp: done()
        }
    }
}
