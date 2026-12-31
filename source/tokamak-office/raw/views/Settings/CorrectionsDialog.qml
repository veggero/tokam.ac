// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import Office as Office

// What is corrected while typing: the kinds of corrections, and what is replaced with what in each language.
// Each change counts at once: there is nothing to apply.
Kirigami.Dialog {
    id: dialog

    title: i18nc("@title:window", "Correct as You Type")
    parent: Overlay.overlay
    preferredWidth: Kirigami.Units.gridUnit * 28
    standardButtons: Kirigami.Dialog.Close
    padding: 0

    // By LibreOffice's names for them.
    readonly property var kinds: [
        { names: ["UseReplacementTable"], text: i18n("Words from the list"), about: i18n("“teh” becomes “the”: the list is under Replacements") },
        { names: ["CapitalAtStartSentence"], text: i18n("Capital at the start of a sentence") },
        { names: ["TwoCapitalsAtStart"], text: i18n("Two capitals at the start of a word"), about: i18n("“WEdding” becomes “Wedding”") },
        { names: ["CorrectAccidentalCapsLock"], text: i18n("Caps Lock left on"), about: i18n("“tHE” becomes “The”, and Caps Lock goes off") },
        { names: ["ReplaceDoubleQuote", "ReplaceSingleQuote", "ChangeAngleQuotes"], text: i18n("Curly quotes"), about: i18n("The ones of the language, for straight ones") },
        { names: ["ChangeDash"], text: i18n("Dashes"), about: i18n("“2020--2026” becomes “2020–2026”") },
        { names: ["ChangeOrdinalNumber"], text: i18n("Raised ends of numbers"), about: i18n("“1st” becomes “1ˢᵗ”") },
        { names: ["SetInetAttribute", "SetDOIAttribute"], text: i18n("Links"), about: i18n("Web and e-mail addresses can be clicked") },
        { names: ["ChangeUnderlineWeight"], text: i18n("Marks around words"), about: i18n("*bold*, /italic/, _underlined_ and -struck out- become so") },
        { names: ["RemoveDoubleSpaces"], text: i18n("One space at a time"), about: i18n("A second one is not typed") },
        { names: ["AddNonBreakingSpace"], text: i18n("Space before punctuation"), about: i18n("In French, before : ; ! and ?") },
    ]
    readonly property var on: (Office.AppSettings.corrected || Office.EngineSettings.corrections()).split(" ")
    function turn(names, on) {
        const now = [].concat(...dialog.kinds.map(k => k.names)).filter(n => names.includes(n) ? on : dialog.on.includes(n)).join(" ") || "nothing"
        Office.AppSettings.corrected = now === Office.EngineSettings.corrections() ? "" : now
        // Asked for here, it is wanted.
        if (on) Office.AppSettings.autocorrect = true
    }

    Office.Replacements { id: replacements }
    onOpened: {
        const system = Office.AppSettings.language || Qt.locale().name.replace("_", "-")
        if (replacements.language === "") replacements.language = languages.choices.some(c => c.id === system) ? system : "und"
    }

    ColumnLayout {
        spacing: 0
        TabBar {
            id: tabs
            Layout.fillWidth: true
            // The tab shown is wider at its foot, which must not leave the dialog.
            leftPadding: Kirigami.Units.largeSpacing
            TabButton { text: i18nc("@title:tab what is corrected while typing", "Corrections") }
            TabButton { text: i18nc("@title:tab words replaced while typing", "Replacements") }
        }
        Office.PageStack {
            clip: true
            Layout.fillWidth: true
            Layout.fillHeight: true
            // As high as there is room for: the pages scroll by themselves.
            Layout.preferredHeight: Math.min(Kirigami.Units.gridUnit * 27, (dialog.parent?.height ?? 0) - Kirigami.Units.gridUnit * 13)
            currentIndex: tabs.currentIndex

            ScrollView {
                id: page
                contentWidth: availableWidth
                ColumnLayout {
                    width: page.availableWidth
                    spacing: 0
                    Repeater {
                        model: dialog.kinds
                        SettingsRow {
                            id: kind
                            required property var modelData
                            readonly property bool on: modelData.names.every(n => dialog.on.includes(n))
                            text: modelData.text
                            description: modelData.about ?? ""
                            activatable: true
                            onClicked: dialog.turn(modelData.names, !kind.on)
                            Switch {
                                id: toggle
                                Accessible.name: kind.text
                                focusPolicy: Qt.NoFocus
                                Office.TickFollows {
                                    button: toggle
                                    on: kind.on && Office.AppSettings.autocorrect
                                    onAsked: (wanted) => dialog.turn(kind.modelData.names, wanted)
                                }
                            }
                        }
                    }
                }
            }

            ColumnLayout {
                spacing: 0
                onVisibleChanged: if (visible) typed.forceActiveFocus()
                RowLayout {
                    Layout.fillWidth: true
                    Layout.margins: Kirigami.Units.largeSpacing
                    Layout.bottomMargin: Kirigami.Units.smallSpacing
                    spacing: Kirigami.Units.smallSpacing
                    SettingChoice {
                        id: languages
                        Accessible.name: i18n("Language")
                        Layout.fillWidth: true
                        choices: replacements.languages()
                        value: replacements.language
                        onChosen: (id) => replacements.language = id
                    }
                    Kirigami.SearchField {
                        Layout.fillWidth: true
                        Layout.preferredWidth: languages.Layout.preferredWidth
                        focusSequences: []
                        onTextChanged: replacements.search = text
                    }
                }
                RowLayout {
                    Layout.fillWidth: true
                    Layout.margins: Kirigami.Units.largeSpacing
                    Layout.topMargin: Kirigami.Units.smallSpacing
                    spacing: Kirigami.Units.smallSpacing
                    TextField {
                        id: typed
                        Layout.fillWidth: true
                        Layout.preferredWidth: Kirigami.Units.gridUnit * 6
                        placeholderText: i18nc("@info:placeholder what is replaced when typed", "Typed")
                        // One already in the list is changed.
                        onTextEdited: {
                            const now = replacements.of(text)
                            if (now === "") return
                            replacement.text = now
                            list.positionViewAtIndex(replacements.rowOf(text), ListView.Center)
                        }
                        onAccepted: replacement.forceActiveFocus()
                        Keys.onReturnPressed: accepted()
                    }
                    Label { text: "→"; color: Kirigami.Theme.disabledTextColor; Accessible.ignored: true }
                    TextField {
                        id: replacement
                        Layout.fillWidth: true
                        Layout.preferredWidth: Kirigami.Units.gridUnit * 10
                        placeholderText: i18nc("@info:placeholder", "Replaced with")
                        onAccepted: put.click()
                        Keys.onReturnPressed: accepted()
                    }
                    Button {
                        id: put
                        readonly property bool known: replacements.changed !== undefined && replacements.of(typed.text) !== ""
                        text: known ? i18nc("@action:button", "Change") : i18nc("@action:button", "Add")
                        icon.name: known ? "document-edit" : "list-add"
                        enabled: typed.text.trim() !== "" && replacement.text !== "" && replacements.of(typed.text) !== replacement.text
                        onClicked: {
                            replacements.put(typed.text.trim(), replacement.text)
                            list.positionViewAtIndex(replacements.rowOf(typed.text.trim()), ListView.Center)
                            typed.clear()
                            replacement.clear()
                            typed.forceActiveFocus()
                        }
                    }
                }
                Kirigami.Separator { Layout.fillWidth: true }
                ScrollView {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    // Easy to take hold of in a list of thousands.
                    ScrollBar.vertical.minimumSize: 0.08
                    ListView {
                        id: list
                        // A page not on show has no height yet: every one of the thousands would be made.
                        model: list.height > 0 && list.height < 10000 && tabs.currentIndex === 1 ? replacements : null
                        clip: true
                        reuseItems: true
                        delegate: ItemDelegate {
                            id: row
                            // `typed` and `replacement` are the fields' names here.
                            required property var model
                            required property int index
                            width: ListView.view.width
                            highlighted: row.model.typed === typed.text
                            readonly property color ink: row.highlighted ? Kirigami.Theme.highlightedTextColor : Kirigami.Theme.textColor
                            onClicked: { typed.text = row.model.typed; replacement.text = row.model.replacement; replacement.forceActiveFocus() }
                            contentItem: RowLayout {
                                spacing: Kirigami.Units.largeSpacing
                                Label { Layout.preferredWidth: list.width * 0.38; text: row.model.typed; color: row.ink; elide: Text.ElideRight; textFormat: Text.PlainText }
                                Label { Layout.fillWidth: true; text: row.model.replacement; color: row.ink; elide: Text.ElideRight; textFormat: Text.PlainText }
                                Office.TipToolButton {
                                    opacity: row.hovered || row.highlighted || activeFocus ? 1 : 0
                                    icon.name: "edit-delete-remove"
                                    display: AbstractButton.IconOnly
                                    text: i18n("Remove “%1”", row.model.typed)
                                    onClicked: replacements.remove(row.model.typed)
                                }
                            }
                        }
                        Kirigami.PlaceholderMessage {
                            anchors.centerIn: parent
                            width: parent.width - Kirigami.Units.gridUnit * 4
                            visible: list.count === 0
                            icon.name: replacements.search === "" ? "autocorrection" : "search"
                            text: replacements.search === "" ? i18n("Nothing replaced yet") : i18n("Nothing found")
                        }
                    }
                }
            }
        }
        Kirigami.Separator { Layout.fillWidth: true }
    }

    footerLeadingComponent: Button {
        visible: tabs.currentIndex === 0 ? Office.AppSettings.corrected !== "" : replacements.changed && replacements.language !== "und"
        text: i18nc("@action:button", "Use the Defaults")
        icon.name: "edit-undo"
        onClicked: tabs.currentIndex === 0 ? Office.AppSettings.corrected = "" : replacements.reset()
    }
}
