// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import Office as Office

// Where the cell is and what is written in it. The keys typed here go to
// LibreOffice as the ones typed in the cell do, and it says what the line then
// holds: both are always the same text.
RowLayout {
    id: bar

    readonly property Office.OfficeDocument document: Office.Editing.document
    readonly property Item view: Office.Editing.view
    // What the cell holds, and what of it is selected as it is written.
    property string text
    property int from: 0
    property int to: 0
    readonly property bool editing: bar.document?.context === "EditCell"
    readonly property bool formula: bar.editing && /^[=+-]/.test(bar.text)
    readonly property alias field: field
    readonly property alias names: names
    property bool expanded: false
    readonly property int lines: bar.expanded ? 6 : 1
    // One line is as high as the name beside it.
    readonly property real lineHeight: names.implicitHeight

    spacing: Kirigami.Units.smallSpacing

    Binding { target: bar.view; property: "writingFormula"; value: bar.formula; when: bar.view }

    // A place is a paragraph and a place in it, here in the whole text.
    function placeOf(paragraph, at) { return bar.text.split("\n").slice(0, paragraph).reduce((sum, line) => sum + line.length + 1, 0) + at }
    function paragraphOf(at) {
        const before = bar.text.slice(0, at).split("\n")
        return [before.length - 1, before[before.length - 1].length]
    }
    // Writing goes on here, with this much selected. LibreOffice begins it only with a click.
    function write(from, to) {
        const [fromLine, fromAt] = bar.paragraphOf(from), [toLine, toAt] = bar.paragraphOf(to)
        const tell = (cmd, ...data) => bar.document.dialogEvent("-3", { id: "sc_input_window", cmd, type: "drawingarea", data: data.join(";") })
        if (!bar.editing) { tell("mousedown", 0, 0); tell("mouseup", 0, 0) }
        tell("textselection", fromAt, toAt, fromLine, toLine)
    }
    // Ends the writing, taking it or not; the cursor stays where it is.
    function finish(taken) {
        bar.view.forceActiveFocus()
        if (!bar.editing) return
        const cell = bar.view.cursorCells
        if (!taken) return cancelling.triggered()
        bar.document.press(1280)
        bar.document.run("GoToCell", { ToPoint: bar.view.sheet.rangeName(Qt.rect(cell.x, cell.y, 1, 1)) })
    }
    // The first Escapes may only take away what LibreOffice says about a function, where nobody sees it.
    Timer {
        id: cancelling
        interval: 100
        onTriggered: if (bar.editing) { bar.document.press(1281); restart() }
    }
    onEditingChanged: if (!bar.editing && input.activeFocus) bar.view.forceActiveFocus()
    // The text is not what it was, by typing or by pointing at cells.
    signal changed()

    // The first may be said before this is here.
    property bool told: false
    function begin() { if (!bar.told) { bar.text = bar.document.cell.formula ?? ""; input.take() } }
    Component.onCompleted: bar.begin()

    Connections {
        target: bar.document
        function onCellChanged() { bar.begin() }
        function onDialogMessage(message) {
            if (message.jsontype !== "formulabar" || message.action !== "action" || message.data?.action_type !== "setText") return
            bar.told = true
            const before = bar.text
            bar.text = message.data.text ?? ""
            const [from, to, fromLine, toLine] = (message.data.selection ?? "0;0;0;0").split(";").map(Number)
            bar.from = bar.placeOf(fromLine ?? 0, from)
            bar.to = bar.placeOf(toLine ?? 0, to)
            input.take()
            if (bar.editing && bar.text !== before) bar.changed()
        }
    }

    Office.NameBox {
        id: names
        bar: bar
        Layout.preferredWidth: Kirigami.Units.gridUnit * 6.5
        Layout.alignment: Qt.AlignTop
    }
    Office.CommandButton {
        command: "FunctionDialog"
        label: i18n("Insert Function")
        Layout.alignment: Qt.AlignTop
    }

    ScrollView {
        id: field
        Layout.fillWidth: true
        Layout.preferredHeight: Math.round(metrics.lineSpacing * bar.lines + input.topPadding + input.bottomPadding)
        Layout.alignment: Qt.AlignTop
        ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
        ScrollBar.vertical.policy: bar.expanded ? ScrollBar.AsNeeded : ScrollBar.AlwaysOff
        FontMetrics { id: metrics; font: input.font }

        TextArea {
            id: input
            objectName: "formulaInput"
            wrapMode: bar.expanded ? TextEdit.WrapAnywhere : TextEdit.NoWrap
            textFormat: TextEdit.PlainText
            topPadding: (bar.lineHeight - metrics.lineSpacing) / 2
            bottomPadding: topPadding
            rightPadding: buttons.visible ? buttons.width + Kirigami.Units.smallSpacing * 2 : leftPadding
            inputMethodHints: Qt.ImhNoPredictiveText | Qt.ImhNoAutoUppercase
            Accessible.name: i18n("Contents of the cell")

            function take() {
                if (input.text !== bar.text) input.text = bar.text
                if (pointer.pressed) return
                input.select(bar.from, bar.to)
            }
            onActiveFocusChanged: if (activeFocus && focusReason !== Qt.MouseFocusReason && !bar.editing) bar.write(input.length, input.length)

            Office.KeyRelay {
                from: input
                to: bar.view
                keys: help.keys
                onCaught: (key) => help.take(key)
            }
            Office.FormulaColors {
                target: input.textDocument
                references: bar.formula ? bar.view.references : []
                quoted: Kirigami.Theme.positiveTextColor
            }
            // The text is selected here at once, and said when the button is let go.
            MouseArea {
                id: pointer
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                cursorShape: Qt.IBeamCursor
                property int anchor: 0
                // Above and below the line is on it too.
                function place(event) { return input.positionAt(event.x, Math.max(input.topPadding, Math.min(event.y, input.height - input.bottomPadding - 1))) }
                onPressed: (event) => {
                    const at = pointer.place(event)
                    if (event.button === Qt.RightButton) {
                        if (!bar.editing) bar.write(at, at)
                        input.forceActiveFocus(Qt.MouseFocusReason)
                        return menu.popup()
                    }
                    pointer.anchor = event.modifiers & Qt.ShiftModifier ? input.selectionStart : at
                    input.select(pointer.anchor, at)
                }
                onPositionChanged: (event) => { if (event.buttons & Qt.LeftButton) input.select(pointer.anchor, pointer.place(event)) }
                onReleased: (event) => {
                    if (event.button !== Qt.LeftButton) return
                    bar.write(input.selectionStart, input.selectionEnd)
                    input.forceActiveFocus(Qt.MouseFocusReason)
                }
                onDoubleClicked: { input.selectWord(); bar.write(input.selectionStart, input.selectionEnd) }
            }
            Menu {
                id: menu
                Office.CommandEntry { command: "Cut" }
                Office.CommandEntry { command: "Copy" }
                Office.CommandEntry { command: "Paste" }
                MenuSeparator {}
                Office.CommandEntry { command: "SelectAll"; onTriggered: bar.write(0, input.length) }
            }
        }
        Row {
            id: buttons
            parent: field
            visible: bar.editing
            anchors.right: parent.right
            anchors.rightMargin: Kirigami.Units.smallSpacing
            y: Math.round((bar.lineHeight - height) / 2)
            Office.MiniButton { icon.name: "dialog-cancel"; tip: i18n("Leave the cell as it was (Escape)"); onClicked: bar.finish(false) }
            Office.MiniButton { icon.name: "dialog-ok-apply"; tip: i18n("Done (Enter)"); onClicked: bar.finish(true) }
        }
    }
    Office.MiniButton {
        icon.name: bar.expanded ? "arrow-up" : "arrow-down"
        tip: bar.expanded ? i18n("One line") : i18n("More lines")
        Layout.alignment: Qt.AlignTop
        Layout.topMargin: Math.round((bar.lineHeight - height) / 2)
        onClicked: bar.expanded = !bar.expanded
    }

    Office.FormulaHelp {
        id: help
        bar: bar
        input: input
    }
}
