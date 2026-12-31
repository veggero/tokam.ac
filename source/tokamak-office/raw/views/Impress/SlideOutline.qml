// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import Office as Office

// The words of the slides one after the other: every title, and the lines of its text under it. Return starts
// another line, Tab and Shift+Tab move one a level in or out, and Backspace joins one to the line before.
FocusScope {
    id: root

    required property Office.Slides slides

    Office.OfficeQuery { id: query; document: root.slides.document; script: "impress.outline"; follows: Office.OfficeQuery.Content; active: root.visible }
    // [{ title, titled, body, lines: [{ text, level }] }]
    property var all: []
    readonly property bool writing: waiting.running
    Connections {
        target: query
        function onValueChanged() { if (!root.writing && JSON.stringify(query.value) !== JSON.stringify(root.all)) root.all = query.value ?? [] }
    }

    // What is typed goes to the slide after a pause, or when another line is gone to.
    property int typed: -1
    Timer { id: waiting; interval: 900; onTriggered: root.settle() }
    function type(slide) { if (root.typed >= 0 && root.typed !== slide) root.settle(); root.typed = slide; waiting.restart() }
    function settle() {
        const slide = root.typed, now = root.all[slide]
        waiting.stop()
        root.typed = -1
        if (!now) return
        root.slides.document.call("impress.setTitle", { slide: slide, text: now.title, title: i18nc("@action:undo", "Title") })
        root.slides.document.call("impress.setLines", { slide: slide, lines: now.lines, title: i18nc("@action:undo", "Outline") }, () => query.refresh())
    }
    onVisibleChanged: if (!visible) root.settle()

    // Where the keys go once the rows are made again: the slide, the line (-1 the title) and the place in it.
    property var next: null
    function change(slide, lines, line, place) {
        const all = root.all.slice()
        all[slide] = Object.assign({}, all[slide], { lines: lines })
        root.next = { slide: slide, line: line, place: place }
        root.all = all
        root.type(slide)
    }
    function go(slide, line, place) {
        const item = list.itemAtIndex(slide)
        if (item) item.take(line, place)
    }
    // To the line over or under this one, over the slides.
    function step(slide, line, by) {
        const to = line + by, count = root.all[slide].lines.length
        if (to >= -1 && to < count) return root.go(slide, to, by < 0 ? -1 : 0)
        const other = slide + by
        if (other < 0 || other >= root.all.length) return
        root.slides.pick(other)
        list.positionViewAtIndex(other, ListView.Contain)
        root.go(other, by < 0 ? root.all[other].lines.length - 1 : -1, by < 0 ? -1 : 0)
    }

    component Line: TextArea {
        id: field
        required property int slide
        // Of the text; -1 for the title.
        required property int line
        property string stored
        text: field.stored
        wrapMode: TextEdit.Wrap
        background: null
        padding: 0
        topPadding: Kirigami.Units.smallSpacing / 2
        bottomPadding: Kirigami.Units.smallSpacing / 2
        Layout.fillWidth: true
        onActiveFocusChanged: if (activeFocus) root.slides.pick(field.slide)
        Component.onCompleted: {
            if (root.next?.slide === field.slide && root.next.line === field.line) Qt.callLater(() => { if (!root.next) return; field.take(root.next.place); root.next = null })
        }
        function take(place) { field.forceActiveFocus(); field.cursorPosition = place < 0 ? field.length : Math.min(place, field.length) }
        onTextEdited: {
            const slide = root.all[field.slide]
            if (field.line < 0) slide.title = field.text.replace(/\n/g, " ")
            else slide.lines[field.line].text = field.text.replace(/\n/g, "\u000b")
            root.type(field.slide)
        }
        Keys.onPressed: (event) => {
            const slide = root.all[field.slide], lines = slide.lines.map(line => Object.assign({}, line)), at = field.line, alone = !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier))
            const empty = field.selectedText === ""
            event.accepted = true
            switch (event.key) {
            case Qt.Key_Return: case Qt.Key_Enter: {
                if (event.modifiers & Qt.ShiftModifier) break
                if (at < 0) {
                    if (!slide.body) return root.step(field.slide, at, 1)
                    lines.unshift({ text: "", level: 0 })
                    return root.change(field.slide, lines, 0, 0)
                }
                const text = lines[at].text, place = field.cursorPosition
                lines.splice(at, 1, { text: text.slice(0, place), level: lines[at].level }, { text: text.slice(place), level: lines[at].level })
                return root.change(field.slide, lines, at + 1, 0)
            }
            case Qt.Key_Tab: case Qt.Key_Backtab: {
                if (at < 0) break
                const level = Math.max(0, Math.min(8, lines[at].level + (event.key === Qt.Key_Tab ? 1 : -1)))
                if (level === lines[at].level) return
                lines[at].level = level
                return root.change(field.slide, lines, at, field.cursorPosition)
            }
            case Qt.Key_Backspace: {
                if (at < 0 || field.cursorPosition > 0 || !empty) break
                if (lines[at].level > 0) { --lines[at].level; return root.change(field.slide, lines, at, 0) }
                if (at === 0) { if (lines[0].text !== "") return; lines.shift(); return root.change(field.slide, lines, -1, -1) }
                const place = lines[at - 1].text.length
                lines[at - 1].text += lines[at].text
                lines.splice(at, 1)
                return root.change(field.slide, lines, at - 1, place)
            }
            case Qt.Key_Delete: {
                if (at < 0 || field.cursorPosition < field.length || !empty || at === lines.length - 1) break
                lines[at].text += lines[at + 1].text
                lines.splice(at + 1, 1)
                return root.change(field.slide, lines, at, field.length)
            }
            case Qt.Key_Up: if (!alone || field.cursorRectangle.y > field.topPadding + 1) break; return root.step(field.slide, at, -1)
            case Qt.Key_Down: if (!alone || field.cursorRectangle.y + field.cursorRectangle.height < field.contentHeight) break; return root.step(field.slide, at, 1)
            case Qt.Key_Escape: root.settle(); return list.forceActiveFocus()
            }
            event.accepted = false
        }
    }

    Pane { anchors.fill: parent; Kirigami.Theme.colorSet: Kirigami.Theme.View; Kirigami.Theme.inherit: false }
    ScrollView {
        anchors.fill: parent
        ScrollBar.horizontal.policy: ScrollBar.AlwaysOff

        ListView {
            id: list
            objectName: "slideOutline"
            model: root.all.length
            clip: true
            focus: true
            activeFocusOnTab: true
            cacheBuffer: height
            topMargin: Kirigami.Units.gridUnit
            bottomMargin: Kirigami.Units.gridUnit
            spacing: Kirigami.Units.gridUnit
            Accessible.role: Accessible.List
            Accessible.name: i18n("Outline")
            Keys.onReturnPressed: root.go(root.slides.current, -1, -1)
            Component.onCompleted: positionViewAtIndex(root.slides.current, ListView.Center)

            delegate: RowLayout {
                id: row
                required property int index
                readonly property var slide: root.all[row.index] ?? ({ title: "", lines: [] })
                readonly property bool current: row.index === root.slides.current
                function take(line, place) { (line < 0 ? title : lines.itemAt(line))?.take(place) }
                width: Math.min(ListView.view.width - Kirigami.Units.gridUnit, Kirigami.Units.gridUnit * 45)
                spacing: Kirigami.Units.largeSpacing

                Kirigami.Badge {
                    text: row.index + 1
                    opacity: row.current ? 1 : 0.7
                    Layout.alignment: Qt.AlignTop
                    Layout.leftMargin: Kirigami.Units.gridUnit
                    Layout.topMargin: Kirigami.Units.smallSpacing
                    Layout.minimumWidth: Kirigami.Units.gridUnit * 1.5
                    TapHandler { onTapped: root.slides.pick(row.index) }
                }
                ColumnLayout {
                    spacing: 0
                    Line {
                        id: title
                        slide: row.index
                        line: -1
                        stored: row.slide.title
                        readOnly: !row.slide.titled
                        font.weight: Font.DemiBold
                        font.pointSize: Kirigami.Theme.defaultFont.pointSize * 1.2
                        placeholderText: row.slide.titled ? i18nc("@info:placeholder", "Title") : root.slides.all[row.index]?.name ?? ""
                    }
                    Repeater {
                        id: lines
                        model: row.slide.lines
                        RowLayout {
                            id: line
                            required property int index
                            required property var modelData
                            function take(place) { words.take(place) }
                            spacing: Kirigami.Units.largeSpacing
                            Layout.leftMargin: line.modelData.level * Kirigami.Units.gridUnit * 1.5
                            Label { text: ["•", "–", "•", "–", "»"][line.modelData.level] ?? "»"; opacity: 0.7; Layout.alignment: Qt.AlignTop; Layout.topMargin: words.topPadding }
                            Line { id: words; slide: row.index; line: line.index; stored: line.modelData.text.replace(/\u000b/g, "\n") }
                        }
                    }
                }
            }
        }
    }
}
