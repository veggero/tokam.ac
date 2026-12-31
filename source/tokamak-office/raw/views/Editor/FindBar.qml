// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import Office as Office

// Finds words in the document as they are typed, and replaces them: over its corner, until Escape.
Item {
    id: root

    property Office.OfficeDocument document: Office.Editing.document
    property Item view: Office.Editing.view
    property bool shown: false
    property bool replacing: false
    property alias text: field.text
    // How many there are and which of them is selected, from 1; -1 before it is known.
    property int count: -1
    property int at: 0
    property int replaced: -1
    // Where the search began: what is typed is looked for from there, not from what the letters before it found.
    property point from

    function open(replacing) {
        root.replacing = !!replacing
        root.from = Qt.point(Math.max(1, root.view.caretPlace.x), Math.max(1, root.view.caretPlace.y))
        root.shown = true
        field.forceActiveFocus(Qt.ShortcutFocusReason)
        // In a sheet a cell is always selected: what was looked for before stays.
        const kept = field.text !== "" && root.document.kind === Office.OfficeDocument.Spreadsheet
        root.document.selectedText(text => {
            if (!kept && text !== "" && text.length < 200 && !/[\n\t]/.test(text)) field.text = text
            field.selectAll()
            root.look()
        })
    }
    function close() {
        root.shown = false
        root.view?.forceActiveFocus()
    }
    readonly property var how: ({ text: field.text, matchCase: matchCase.checked, words: wholeWords.checked, expression: expression.checked })
    onHowChanged: if (root.shown) root.look()
    function look() {
        root.replaced = -1
        if (field.text === "") { root.count = -1; return }
        const asked = root.how
        root.document.call("find.count", asked, found => { if (asked === root.how && found) { root.count = found.count; root.at = found.at } })
    }
    // command: 0 finds, 2 replaces what is selected and finds the next
    function search(command, backward, from) {
        if (field.text === "") return
        const values = {
            "SearchItem.SearchString": field.text,
            "SearchItem.ReplaceString": instead.text,
            "SearchItem.Backward": !!backward,
            "SearchItem.Command": { type: "unsigned short", value: command },
            "SearchItem.SearchFlags": { type: "long", value: wholeWords.checked ? 16 : 0 },
            "SearchItem.TransliterateFlags": { type: "long", value: matchCase.checked ? 0 : 256 },
            "SearchItem.AlgorithmType": { type: "short", value: expression.checked ? 1 : 0 },
            "SearchItem.AlgorithmType2": { type: "short", value: expression.checked ? 2 : 1 },
            "Quiet": true
        }
        if (from) {
            values["SearchItem.SearchStartPointX"] = { type: "long", value: Math.round(from.x) }
            values["SearchItem.SearchStartPointY"] = { type: "long", value: Math.round(from.y) }
        }
        root.document.run("ExecuteSearch", values)
        root.look()
    }
    function find(backward) {
        if (field.text === "") return root.open()
        root.search(0, backward)
    }
    function replaceAll() {
        if (field.text === "") return
        root.document.call("find.replaceAll", Object.assign({ with: instead.text, title: i18n("Replace All") }, root.how), count => {
            root.look()
            root.replaced = count ?? 0
        })
    }

    visible: bar.y > -bar.height
    clip: true
    implicitWidth: bar.implicitWidth + Kirigami.Units.largeSpacing * 2
    implicitHeight: bar.implicitHeight + Kirigami.Units.largeSpacing * 3

    component Tool: Office.TipToolButton { display: AbstractButton.IconOnly }

    Pane {
        id: bar
        x: Kirigami.Units.largeSpacing
        y: root.shown ? Kirigami.Units.largeSpacing : -height - 1
        Behavior on y { NumberAnimation { duration: Kirigami.Units.longDuration; easing.type: Easing.OutCubic } }
        padding: Kirigami.Units.largeSpacing
        background: Office.FloatingSurface {}
        contentItem: GridLayout {
            columns: 2
            columnSpacing: Kirigami.Units.smallSpacing
            rowSpacing: Kirigami.Units.smallSpacing
            Keys.onEscapePressed: root.close()

            Kirigami.SearchField {
                id: field
                objectName: "findField"
                placeholderText: i18n("Find in document")
                Layout.preferredWidth: Kirigami.Units.gridUnit * 13
                focusSequences: []
                autoAccept: false
                onTextEdited: typed.restart()
                Timer { id: typed; interval: 250; onTriggered: root.search(0, false, root.from) }
                Keys.onReturnPressed: (event) => root.find(event.modifiers & Qt.ShiftModifier)
                Keys.onEnterPressed: (event) => root.find(event.modifiers & Qt.ShiftModifier)
                KeyNavigation.tab: root.replacing ? instead : null
            }
            RowLayout {
                spacing: Kirigami.Units.smallSpacing
                Tool { icon.name: "go-up"; text: i18n("Find Previous (Shift+Enter)"); enabled: root.count !== 0 && field.text !== ""; onClicked: root.find(true) }
                Tool { icon.name: "go-down"; text: i18n("Find Next (Enter)"); enabled: root.count !== 0 && field.text !== ""; onClicked: root.find(false) }
                Tool { id: matchCase; icon.name: "format-text-superscript"; text: i18n("Match Case"); checkable: true; onToggled: root.search(0, false, root.from) }
                Tool { id: wholeWords; icon.name: "text-field"; text: i18n("Whole Words"); checkable: true; onToggled: root.search(0, false, root.from) }
                Tool { id: expression; icon.name: "code-context"; text: i18n("Regular Expression"); checkable: true; onToggled: root.search(0, false, root.from) }
                Label {
                    Layout.fillWidth: true
                    Layout.minimumWidth: Math.ceil(widest.width)
                    horizontalAlignment: Text.AlignHCenter
                    TextMetrics { id: widest; text: i18n("%1 of %2", "00", "000") }
                    text: root.replaced >= 0 ? i18np("%1 replaced", "%1 replaced", root.replaced)
                        : root.count < 0 || field.text === "" ? ""
                        : root.count === 0 ? i18n("Not found")
                        : root.at > 0 ? i18nc("@info which of the places found this is", "%1 of %2", root.at, root.count)
                        : i18np("%1 found", "%1 found", root.count)
                    color: root.count === 0 && root.replaced < 0 ? Kirigami.Theme.negativeTextColor : Kirigami.Theme.textColor
                }
                Tool { icon.name: "edit-find-replace"; text: Office.Keymap.tip(i18n("Replace"), "edit.replace"); checkable: true; checked: root.replacing; onToggled: root.replacing = checked }
                Tool { icon.name: "window-close-symbolic"; text: i18n("Close (Escape)"); onClicked: root.close() }
            }

            TextField {
                id: instead
                objectName: "replaceField"
                visible: root.replacing
                placeholderText: i18n("Replace with")
                Layout.fillWidth: true
                Keys.onReturnPressed: root.search(2)
                Keys.onEnterPressed: root.search(2)
            }
            RowLayout {
                visible: root.replacing
                spacing: Kirigami.Units.smallSpacing
                Button { text: i18nc("@action:button", "Replace"); enabled: root.count > 0; onClicked: root.search(2) }
                Button { text: i18nc("@action:button", "Replace All"); enabled: root.count > 0; onClicked: root.replaceAll() }
                Item { Layout.fillWidth: true }
                Tool { icon.name: "configure"; text: i18n("More Options…"); onClicked: { root.close(); root.document.run("SearchDialog") } }
            }
        }
    }
}
