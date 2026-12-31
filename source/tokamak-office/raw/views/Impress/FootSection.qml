// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import Office as Office

// The number, the words and the date at the foot of the slides picked.
Office.PanelSection {
    id: section

    required property Office.Slides slides
    title: i18nc("@title:group what is at the foot of a slide", "Footer")
    name: "slide.foot"

    Office.OfficeQuery {
        id: query
        document: section.slides.document
        script: "impress.foot"
        arguments: ({ slides: section.slides.picked })
        active: section.visible
    }
    readonly property var now: query.value ?? ({})
    function set(values, title) {
        query.expect(values)
        section.slides.document.call("impress.setFoot", { slides: section.slides.picked, values: values, title: title }, () => query.refresh())
    }
    // A text typed is the slide's when it is left.
    component Words: TextField {
        id: field
        required property string stored
        signal settled(string text)
        Layout.fillWidth: true
        text: field.stored
        onStoredChanged: if (!activeFocus) text = stored
        onEditingFinished: if (text !== field.stored) field.settled(text)
        Keys.onEscapePressed: { text = field.stored; Office.Editing.view.forceActiveFocus() }
    }

    Office.SwitchSetting { text: i18nc("@option:check at the foot of a slide", "Slide number"); on: section.now.IsPageNumberVisible ?? false; onAsked: (wanted) => section.set({ IsPageNumberVisible: wanted }, text) }
    Office.SwitchSetting { text: i18nc("@option:check at the foot of a slide", "Text"); on: section.now.IsFooterVisible ?? false; onAsked: (wanted) => section.set({ IsFooterVisible: wanted }, text) }
    Words {
        visible: section.now.IsFooterVisible ?? false
        stored: section.now.FooterText ?? ""
        placeholderText: section.now.FooterText === null ? i18nc("@info several values that differ", "Mixed") : i18nc("@info:placeholder", "Text at the foot of the slide")
        onSettled: (text) => section.set({ FooterText: text }, i18nc("@action:undo", "Footer Text"))
    }
    Office.SwitchSetting { text: i18nc("@option:check at the foot of a slide", "Date"); on: section.now.IsDateTimeVisible ?? false; onAsked: (wanted) => section.set({ IsDateTimeVisible: wanted }, text) }
    Office.JoinedButtons {
        visible: section.now.IsDateTimeVisible ?? false
        fill: true
        Layout.fillWidth: true
        model: [{ text: i18nc("a date that is kept up to date", "Today’s") }, { text: i18nc("a date that stays", "Fixed") }]
        currentIndex: section.now.IsDateTimeFixed === null ? -1 : section.now.IsDateTimeFixed ? 1 : 0
        onActivated: (index) => section.set({ IsDateTimeFixed: index === 1 }, i18nc("@action:undo", "Date"))
    }
    Office.OptionsCombo {
        visible: (section.now.IsDateTimeVisible ?? false) && section.now.IsDateTimeFixed === false
        // LibreOffice's numbers for how dates are written: 4 to 9, after two that are as one of these.
        readonly property var formats: [4, 5, 6, 7, 8, 9]
        readonly property string brief: Qt.locale().dateFormat(Locale.ShortFormat).replace(/y+/, "yy")
        readonly property string whole: Qt.locale().dateFormat(Locale.LongFormat)
        readonly property string plain: whole.replace(/[,.]?\s*dddd[,.]?\s*/, "")
        options: [brief, brief.replace("yy", "yyyy"), plain.replace("MMMM", "MMM"), plain, whole.replace("dddd", "ddd"), whole].map(format => new Date().toLocaleDateString(Qt.locale(), format))
        Accessible.name: i18nc("@label:listbox", "Date format")
        storedIndex: formats.indexOf(({ 0: 4, 1: 4, 2: 4, 3: 7 })[section.now.DateTimeFormat & 15] ?? section.now.DateTimeFormat & 15)
        onActivated: (index) => section.set({ DateTimeFormat: formats[index] }, i18nc("@action:undo", "Date Format"))
    }
    Words {
        visible: (section.now.IsDateTimeVisible ?? false) && section.now.IsDateTimeFixed === true
        stored: section.now.DateTimeText ?? ""
        placeholderText: section.now.DateTimeText === null ? i18nc("@info several values that differ", "Mixed") : i18nc("@info:placeholder", "Date")
        onSettled: (text) => section.set({ DateTimeText: text }, i18nc("@action:undo", "Date"))
    }
    Button {
        visible: section.slides.count > 1
        text: i18nc("@action:button this footer on every slide", "Apply to All Slides")
        icon.name: "edit-duplicate"
        Layout.fillWidth: true
        onClicked: {
            const values = {}
            for (const name of ["IsPageNumberVisible", "IsFooterVisible", "FooterText", "IsDateTimeVisible", "IsDateTimeFixed", "DateTimeText", "DateTimeFormat"]) if (section.now[name] !== null) values[name] = section.now[name]
            section.slides.document.call("impress.setFoot", { values: values, title: i18nc("@action:undo", "Footer of All Slides") }, () => query.refresh())
        }
    }
}
