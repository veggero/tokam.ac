// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import Office as Office

// What helps writing a formula, under where it is written: the functions and
// names that begin with what was typed, and what a function wants, with the
// argument the caret is at.
Item {
    id: help

    required property Item bar
    required property Item input
    readonly property Office.OfficeDocument document: help.bar.document
    readonly property Item view: help.bar.view
    readonly property var functions: Office.FunctionIndex.functions
    // Of the workbook.
    property var names: []
    // The keys the list wants, while it is there.
    readonly property var keys: !list.opened ? help.bar.editing || help.input.activeFocus ? [Qt.Key_Escape] : [] : [Qt.Key_Up, Qt.Key_Down, Qt.Key_PageUp, Qt.Key_PageDown, Qt.Key_Escape,
        ...list.items[list.current]?.name.toUpperCase() === help.word.toUpperCase() && !list.items[list.current].function ? [] : [Qt.Key_Tab, Qt.Key_Return, Qt.Key_Enter]]
    // The ones most formulas are made of come first.
    readonly property var usual: ["SUM", "AVERAGE", "COUNT", "COUNTA", "MAX", "MIN", "IF", "IFERROR", "ROUND", "SUMIF", "SUMIFS", "COUNTIF", "COUNTIFS", "AVERAGEIF", "XLOOKUP", "VLOOKUP", "INDEX", "MATCH", "TODAY", "DATE", "TEXT", "CONCAT", "AND", "OR", "NOT"]
    // Told to go with Escape, until the word changes.
    property bool waved: false

    readonly property string before: help.bar.formula ? help.bar.text.slice(0, help.bar.to) : ""
    // Not inside a text between quotes.
    readonly property bool outside: (help.before.split('"').length - 1) % 2 === 0
    readonly property string word: help.outside ? /(^|[^\w.\u00aa-\uffff$!'])([A-Za-z_\u00aa-\uffff][\w.\u00aa-\uffff]*)$/.exec(help.before)?.[2] ?? "" : ""
    readonly property var call: help.outside ? help.innermost(help.before) : null
    readonly property var asking: help.call ? help.functions.find(f => f.name === help.call.name.toUpperCase()) ?? null : null

    onWordChanged: { help.waved = false; list.close() }
    onNamesChanged: if (help.typing) help.update()
    onFunctionsChanged: if (help.typing) help.update()
    // The word was just typed: only then is there something to finish.
    property bool typing: false
    onBeforeChanged: help.typing = false

    Connections {
        target: help.bar
        function onChanged() { help.typing = true; help.update() }
        function onFormulaChanged() {
            if (!help.bar.formula) return list.close()
            Office.FunctionIndex.load(help.document)
        }
    }
    Connections {
        target: help.document
        function onContextChanged() { if (help.bar.editing) help.document.call("calc.names", {}, names => help.names = names) }
    }

    Office.KeyRelay {
        from: help.view
        keys: help.keys
        onCaught: (key) => help.take(key)
    }

    // The function the caret is among the arguments of, and which of them: { name, argument }.
    function innermost(text) {
        const open = []
        let quoted = false
        for (let i = 0; i < text.length; ++i) {
            const c = text[i]
            if (c === '"') quoted = !quoted
            if (quoted) continue
            if (c === "(") open.push({ name: /[A-Za-z_\u00aa-\uffff][\w.\u00aa-\uffff]*$/.exec(text.slice(0, i))?.[0] ?? "", argument: 0 })
            else if (c === ")") open.pop()
            else if (open.length && (c === ";" || c === "," && Qt.locale().decimalPoint !== ",")) open[open.length - 1].argument++
        }
        return open.length && open[open.length - 1].name !== "" ? open[open.length - 1] : null
    }
    function update() {
        const typed = help.word.toUpperCase()
        const rank = f => f.name === typed ? -1 : (help.usual.indexOf(f.name) + help.usual.length + 1) % (help.usual.length + 1)
        const begins = one => one.name.toUpperCase().startsWith(typed)
        const found = typed === "" || help.waved ? [] : [
            ...help.names.filter(begins).map(n => ({ name: n.name, text: n.content, icon: "tag" })),
            ...help.functions.filter(begins).sort((a, b) => rank(a) - rank(b) || a.name.localeCompare(b.name)).map(f => ({ name: f.name, text: f.text, icon: "code-function", function: true })),
        ]
        // Written out: nothing left to help with.
        if (!found.length || found.length === 1 && found[0].name.toUpperCase() === typed) return list.close()
        list.current = 0
        list.items = found
        list.open()
    }
    function take(key) {
        if (!list.opened) return help.bar.finish(false)
        if (key === Qt.Key_Escape) help.waved = true
        list.handleKey({ key })
    }

    // Under the caret, of the line or of the cell.
    readonly property bool above: help.input.activeFocus
    readonly property rect caret: help.above ? help.input.cursorRectangle : help.view?.caret ?? Qt.rect(0, 0, 0, 0)

    Office.CompletionPopup {
        id: list
        parent: help.above ? help.input : help.view
        x: Math.min(help.caret.x - Kirigami.Units.gridUnit * 1.6, Math.max(0, (parent?.width ?? 0) - width))
        y: help.caret.y + help.caret.height + Kirigami.Units.smallSpacing
        width: Kirigami.Units.gridUnit * 26
        // The rows keep their own distance from the sides, and a little less from each other.
        leftPadding: 0
        rightPadding: 0
        topPadding: Math.round(Kirigami.Units.smallSpacing / 2)
        bottomPadding: topPadding
        // The rest of the name: LibreOffice closes the bracket.
        onPicked: (item) => { list.close(); help.document.type(item.name.slice(help.word.length) + (item.function ? "(" : "")) }

        contentItem: ListView {
            id: rows
            // Whole rows.
            implicitHeight: contentHeight / Math.max(1, count) * Math.min(count, 8)
            clip: true
            model: list.items
            currentIndex: list.current
            highlightMoveDuration: 0
            boundsBehavior: Flickable.StopAtBounds
            ScrollBar.vertical: ScrollBar { id: bar }
            Kirigami.WheelHandler { target: rows }
            onCurrentIndexChanged: positionViewAtIndex(currentIndex, ListView.Contain)
            delegate: ItemDelegate {
                id: row
                required property var modelData
                required property int index
                width: ListView.view.width - (bar.visible ? bar.width : 0)
                highlighted: ListView.isCurrentItem
                focusPolicy: Qt.NoFocus
                onClicked: list.picked(modelData)
                readonly property color ink: highlighted ? Kirigami.Theme.highlightedTextColor : Kirigami.Theme.textColor
                contentItem: RowLayout {
                    spacing: Kirigami.Units.largeSpacing
                    Kirigami.Icon { source: row.modelData.icon; color: row.ink; Layout.preferredWidth: Kirigami.Units.iconSizes.small; Layout.preferredHeight: Kirigami.Units.iconSizes.small }
                    Label { text: row.modelData.name; color: row.ink }
                    Label { text: row.modelData.text; color: row.ink; elide: Text.ElideRight; opacity: 0.7; Layout.fillWidth: true }
                }
            }
        }
    }

    ToolTip {
        id: hint
        parent: list.parent
        x: Math.max(0, Math.min(help.caret.x - Kirigami.Units.gridUnit, (parent?.width ?? 0) - width))
        y: help.caret.y + help.caret.height + Kirigami.Units.smallSpacing
        // Its layout has none before it is shown.
        width: Math.min(hint.widest, Math.max(signature.implicitWidth, about.implicitWidth)) + leftPadding + rightPadding
        delay: 0
        timeout: -1
        closePolicy: Popup.NoAutoClose
        visible: help.asking !== null && !list.visible && help.caret.height > 0

        // The last arguments of one that takes any number of them stand for all the ones after.
        readonly property var wanted: help.asking?.arguments ?? []
        readonly property int at: Math.min(help.call?.argument ?? 0, hint.wanted.length - 1)
        readonly property real widest: Kirigami.Units.gridUnit * 28
        readonly property string separator: Qt.locale().decimalPoint === "," ? "; " : ", "

        contentItem: ColumnLayout {
            spacing: Math.round(Kirigami.Units.smallSpacing / 2)
            Label {
                id: signature
                textFormat: Text.StyledText
                text: (help.asking?.name ?? "") + "(" + hint.wanted.map((a, i) => {
                    const name = a.optional ? "[" + a.name + "]" : a.name
                    return i === hint.at ? "<b>" + name + "</b>" : name
                }).join(hint.separator) + ")"
                wrapMode: Text.Wrap
                Layout.maximumWidth: hint.widest
            }
            Office.MutedLabel {
                id: about
                text: hint.wanted[hint.at]?.text ?? help.asking?.text ?? ""
                visible: text !== ""
                wrapMode: Text.Wrap
                Layout.maximumWidth: hint.widest
            }
        }
    }
}
