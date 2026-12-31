// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import Office as Office

// What a document says of itself: who worked on it and how much there is of it, its title and the like, and what
// people add to it under names of their own.
Office.FormDialog {
    id: root

    required property Office.OfficeDocument document
    property bool readOnly: false

    // As engine/scripts/properties.mjs has it, and what was changed of it here.
    property var said: null
    property var texts: ({})
    property var custom: []
    property bool fonts: false
    property bool forgets: false

    function ask() {
        root.document.call("properties.get", {}, (said) => {
            if (!said) return
            root.said = said
            root.texts = Object.assign({ Keywords: said.keywords }, said.texts)
            root.custom = said.custom
            root.fonts = said.fonts ?? false
            root.forgets = false
            tabs.currentIndex = 0
            root.open()
        })
    }
    function apply() {
        const was = root.said, changed = {}, texts = {}
        for (const name in was.texts) if (root.texts[name] !== was.texts[name]) texts[name] = root.texts[name]
        if (Object.keys(texts).length > 0) changed.texts = texts
        if (root.texts.Keywords !== was.keywords) changed.keywords = root.texts.Keywords
        const custom = root.custom.map(c => ({ name: c.name.trim(), kind: c.kind, value: c.value })).filter(c => c.name !== "")
        if (JSON.stringify(custom) !== JSON.stringify(was.custom)) changed.custom = custom
        if (was.fonts !== null && root.fonts !== was.fonts) changed.fonts = root.fonts
        if (root.forgets) changed.forget = true
        if (Object.keys(changed).length > 0) root.document.call("properties.set", changed)
        root.close()
    }
    // Two of the same name cannot be.
    readonly property bool valid: { const names = root.custom.map(c => c.name.trim()).filter(n => n !== ""); return new Set(names).size === names.length }

    onOpened: tabs.currentItem.forceActiveFocus(Qt.TabFocusReason)
    lead: leadAction
    title: i18nc("@title:window", "Properties of “%1”", root.document.name)
    preferredWidth: Kirigami.Units.gridUnit * 32
    customFooterActions: [
        Kirigami.Action {
            id: leadAction
            visible: !root.readOnly
            text: i18nc("@action:button", "OK")
            icon.name: "dialog-ok"
            enabled: root.valid
            onTriggered: root.apply()
        },
        Kirigami.Action {
            text: root.readOnly ? i18n("Close") : i18nc("@action:button", "Cancel")
            icon.name: root.readOnly ? "dialog-close" : "dialog-cancel"
            onTriggered: root.close()
        }
    ]

    function moment(at) {
        if (!at || at.when === "") return ""
        const when = new Date(at.when).toLocaleString(Qt.locale(), Locale.ShortFormat)
        return at.by === "" ? when : i18nc("a moment, and who it was done by", "%1, by %2", when, at.by)
    }
    function span(seconds) {
        const hours = Math.floor(seconds / 3600), minutes = Math.round(seconds % 3600 / 60)
        return hours > 0 ? i18nc("a length of time", "%1 h %2 min", hours, minutes) : i18nc("a length of time", "%1 min", minutes)
    }
    function count(number) { return number === undefined || number === null ? "" : Number(number).toLocaleString(Qt.locale(), "f", 0) }

    // Not there where it has nothing to say.
    component Fact: Kirigami.SelectableLabel {
        Layout.fillWidth: true
        visible: text !== ""
        wrapMode: Text.Wrap
    }
    component Written: TextField {
        required property string name
        Layout.preferredWidth: Kirigami.Units.gridUnit * 20
        readOnly: root.readOnly
        text: root.texts[name] ?? ""
        onTextEdited: root.texts[name] = text
    }

    ColumnLayout {
        spacing: Kirigami.Units.largeSpacing

        TabBar {
            id: tabs
            Layout.fillWidth: true
            // Its line goes to the edges of the dialog.
            Layout.leftMargin: -root.leftPadding
            Layout.rightMargin: -root.rightPadding
            leftPadding: Kirigami.Units.largeSpacing
            component Tab: TabButton { focusPolicy: checked ? Qt.StrongFocus : Qt.ClickFocus }
            Tab { text: i18nc("@title:tab", "General") }
            Tab { text: i18nc("@title:tab", "Description") }
            Tab { text: i18nc("@title:tab properties under names people make up", "Your Own") }
        }

        SwipeView {
            id: pages
            interactive: false
            clip: true
            // As tall as the tallest page shown yet: a page not shown has no height.
            property real tallest: 0
            onImplicitHeightChanged: tallest = Math.max(tallest, implicitHeight)
            Layout.fillWidth: true
            Layout.preferredHeight: tallest
            currentIndex: tabs.currentIndex

            Kirigami.FormLayout {
                id: general
                visible: SwipeView.isCurrentItem
                readonly property string file: String(root.document.file)
                readonly property var counts: root.said?.counts ?? ({})
                Fact {
                    Kirigami.FormData.label: i18n("Kind:")
                    text: general.file !== "" ? Office.FileFormats.formatName(general.file.split(".").pop()) : Office.FileFormats.typeName(root.document.kind)
                }
                Fact { Kirigami.FormData.label: i18n("Folder:"); text: general.file !== "" ? Office.Places.folderOf(root.document.file) : "" }
                Fact { Kirigami.FormData.label: i18n("Size:"); text: root.opened ? Office.Places.sizeOf(root.document.file) : "" }
                Fact { Kirigami.FormData.label: i18n("Made:"); text: root.moment(root.forgets ? { when: new Date().toISOString(), by: "" } : root.said?.created) }
                Fact { Kirigami.FormData.label: i18n("Changed:"); text: root.forgets ? "" : root.moment(root.said?.modified) }
                Fact { Kirigami.FormData.label: i18n("Printed:"); text: root.forgets ? "" : root.moment(root.said?.printed) }
                Fact { Kirigami.FormData.label: i18n("Saved:"); text: !root.forgets && root.said?.saves > 1 ? i18np("%1 time", "%1 times", root.said.saves) : "" }
                Fact { Kirigami.FormData.label: i18n("Worked on for:"); text: !root.forgets && root.said?.seconds >= 60 ? root.span(root.said.seconds) : "" }
                Button {
                    visible: !root.readOnly && !root.forgets && (root.said?.created.by !== "" || root.said?.modified.by !== "" || (root.said?.seconds ?? 0) >= 60)
                    text: i18n("Forget Who Worked on It")
                    icon.name: "edit-clear-history"
                    ToolTip.text: i18n("Takes out the names, the dates and the time spent on it")
                    ToolTip.visible: hovered
                    ToolTip.delay: Kirigami.Units.toolTipDelay
                    onClicked: { root.forgets = true; root.texts = Object.assign({}, root.texts, { Author: "" }) }
                }
                Kirigami.Separator { Kirigami.FormData.isSection: true }
                Fact { Kirigami.FormData.label: i18n("Pages:"); text: root.count(general.counts.pages) }
                Fact { Kirigami.FormData.label: i18n("Slides:"); text: root.count(general.counts.slides) }
                Fact { Kirigami.FormData.label: i18n("Objects:"); text: root.count(general.counts.objects) }
                Fact { Kirigami.FormData.label: i18n("Sheets:"); text: root.count(general.counts.sheets) }
                Fact { Kirigami.FormData.label: i18n("Cells written in:"); text: root.count(general.counts.cells) }
                Fact { Kirigami.FormData.label: i18n("Words:"); text: root.count(general.counts.words) }
                Fact { Kirigami.FormData.label: i18n("Characters:"); text: root.count(general.counts.characters) }
                Fact { Kirigami.FormData.label: i18n("Without spaces:"); text: root.count(general.counts.dense) }
                Fact { Kirigami.FormData.label: i18n("Paragraphs:"); text: root.count(general.counts.paragraphs) }
                Fact { Kirigami.FormData.label: i18n("Tables:"); text: root.count(general.counts.tables) }
                Fact { Kirigami.FormData.label: i18n("Pictures:"); text: root.count(general.counts.pictures) }
                Kirigami.Separator { Kirigami.FormData.isSection: true; visible: fonts.visible }
                CheckBox {
                    id: fonts
                    Kirigami.FormData.label: i18n("Fonts:")
                    visible: root.said?.fonts !== null && root.document.kind !== Office.OfficeDocument.None
                    enabled: !root.readOnly
                    text: i18n("Keep them in the file, for computers without them")
                    checked: root.fonts
                    onToggled: root.fonts = checked
                }
            }

            Kirigami.FormLayout {
                visible: SwipeView.isCurrentItem
                Written { name: "Title"; Kirigami.FormData.label: i18n("Title:") }
                Written { name: "Subject"; Kirigami.FormData.label: i18n("Subject:") }
                Written { name: "Author"; Kirigami.FormData.label: i18n("Author:") }
                Written { name: "Keywords"; Kirigami.FormData.label: i18n("Keywords:"); placeholderText: i18n("With commas between them") }
                Written { name: "Publisher"; Kirigami.FormData.label: i18n("Publisher:") }
                Written { name: "Rights"; Kirigami.FormData.label: i18n("Rights:") }
                ScrollView {
                    Kirigami.FormData.label: i18n("Comments:")
                    Kirigami.FormData.labelAlignment: Qt.AlignTop
                    Layout.preferredWidth: Kirigami.Units.gridUnit * 20
                    implicitHeight: Kirigami.Units.gridUnit * 6
                    ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
                    TextArea {
                        readOnly: root.readOnly
                        wrapMode: TextArea.Wrap
                        text: root.texts.Description ?? ""
                        onTextChanged: if (activeFocus) root.texts.Description = text
                        KeyNavigation.priority: KeyNavigation.BeforeItem
                        KeyNavigation.tab: tabs
                    }
                }
            }

            ColumnLayout {
                visible: SwipeView.isCurrentItem
                spacing: Kirigami.Units.smallSpacing
                Repeater {
                    id: rows
                    // By place: what is typed in a row does not make the others anew.
                    model: root.custom.length
                    RowLayout {
                        id: row
                        required property int index
                        readonly property var one: root.custom[row.index] ?? ({ name: "", kind: "text", value: "" })
                        function change(values) { root.custom = root.custom.map((c, i) => i === row.index ? Object.assign({}, c, values) : c) }
                        enabled: !root.readOnly
                        spacing: Kirigami.Units.smallSpacing
                        TextField {
                            Layout.preferredWidth: Kirigami.Units.gridUnit * 9
                            placeholderText: i18n("Name")
                            text: row.one.name
                            onTextEdited: row.change({ name: text })
                            Component.onCompleted: if (text === "") forceActiveFocus()
                        }
                        Office.SettingChoice {
                            Layout.preferredWidth: Kirigami.Units.gridUnit * 7
                            choices: [{ id: "text", text: i18nc("a kind of value", "Text") }, { id: "number", text: i18nc("a kind of value", "Number") },
                                      { id: "date", text: i18nc("a kind of value", "Date") }, { id: "yesno", text: i18nc("a kind of value", "Yes or no") }]
                            value: row.one.kind
                            onChosen: (id) => row.change({ kind: id, value: root.emptyOf(id, row.one.value) })
                        }
                        ComboBox {
                            Layout.fillWidth: true
                            visible: row.one.kind === "yesno"
                            model: [i18n("No"), i18n("Yes")]
                            currentIndex: row.one.value === true ? 1 : 0
                            onActivated: (index) => row.change({ value: index === 1 })
                        }
                        TextField {
                            Layout.fillWidth: true
                            visible: row.one.kind !== "yesno"
                            placeholderText: i18n("Value")
                            text: root.shownValue(row.one)
                            onTextEdited: if (row.one.kind === "text") row.change({ value: text })
                            // Read once it is written: half a date is none. One that cannot be read becomes what it was.
                            onEditingFinished: {
                                const read = root.readValue(row.one.kind, text)
                                if (read !== null) row.change({ value: read })
                                else text = Qt.binding(() => root.shownValue(row.one))
                            }
                        }
                        Office.TipToolButton {
                            icon.name: "edit-delete-remove"
                            display: AbstractButton.IconOnly
                            text: i18n("Remove “%1”", row.one.name)
                            onClicked: root.custom = root.custom.filter((c, i) => i !== row.index)
                        }
                    }
                }
                Kirigami.InlineMessage {
                    Layout.fillWidth: true
                    visible: !root.valid
                    type: Kirigami.MessageType.Warning
                    text: i18n("Two of these have the same name.")
                }
                Kirigami.PlaceholderMessage {
                    Layout.fillWidth: true
                    Layout.topMargin: Kirigami.Units.gridUnit * 2
                    visible: root.custom.length === 0
                    icon.name: "document-properties"
                    text: i18n("Nothing of your own yet")
                    explanation: root.document.kind === Office.OfficeDocument.Text ? i18n("A case number, a due date, a client: fields in the text can show them.") : i18n("A case number, a due date, a client.")
                }
                Button {
                    Layout.alignment: root.custom.length === 0 ? Qt.AlignHCenter : Qt.AlignLeft
                    visible: !root.readOnly
                    text: i18n("Add")
                    icon.name: "list-add"
                    onClicked: root.custom = root.custom.concat([{ name: "", kind: "text", value: "" }])
                }
                Item { Layout.fillHeight: true }
            }
        }
    }

    function emptyOf(kind, before) {
        return kind === "yesno" ? false : kind === "date" ? Qt.formatDate(new Date(), Qt.ISODate) : kind === "number" ? (parseFloat(before) || 0) : typeof before === "string" ? before : String(before)
    }
    function shownValue(one) {
        return one.kind === "date" ? new Date(one.value + "T00:00:00").toLocaleDateString(Qt.locale(), Locale.ShortFormat)
             : one.kind === "number" ? Number(one.value).toLocaleString(Qt.locale(), "f", 6).replace(new RegExp("\\" + Qt.locale().decimalPoint + "?0+$"), "") || "0" : String(one.value)
    }
    // Null for what is no such value.
    function readValue(kind, text) {
        if (kind === "text") return text
        try {
            if (kind === "number") { const number = Number.fromLocaleString(Qt.locale(), text.trim()); return isNaN(number) ? null : number }
            const date = Date.fromLocaleDateString(Qt.locale(), text.trim(), Locale.ShortFormat)
            return isNaN(date.getTime()) ? null : Qt.formatDate(date, Qt.ISODate)
        } catch (e) {
            return null
        }
    }
}
