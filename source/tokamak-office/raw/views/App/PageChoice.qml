// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

// Which pages of a document: all of them, the one on show or those written in.
ColumnLayout {
    id: root

    property bool slides: false
    // The page on show, 0 for none.
    property int current: 0
    // As LibreOffice and printers read them: "" for all, "3", "1-3,5".
    readonly property string range: some.checked ? field.text : one.checked ? String(root.current) : ""
    readonly property bool valid: !some.checked || /^\s*\d+(\s*[-–]\s*\d+)?(\s*[,;]\s*\d+(\s*[-–]\s*\d+)?)*\s*$/.test(field.text)

    function reset() { all.checked = true; field.clear() }

    spacing: Kirigami.Units.smallSpacing
    ButtonGroup { buttons: [all, one, some] }
    RadioButton {
        id: all
        text: i18nc("@option:radio which pages", "All")
        checked: true
    }
    RadioButton {
        id: one
        visible: root.current > 0
        text: root.slides ? i18n("This slide (%1)", root.current) : i18n("This page (%1)", root.current)
    }
    RowLayout {
        spacing: Kirigami.Units.smallSpacing
        RadioButton {
            id: some
            text: root.slides ? i18n("Slides:") : i18n("Pages:")
            onClicked: field.forceActiveFocus()
        }
        TextField {
            id: field
            Layout.preferredWidth: Kirigami.Units.gridUnit * 9
            placeholderText: i18nc("an example of a range of pages", "1-3, 5")
            onTextEdited: some.checked = true
            Accessible.name: some.text
        }
    }
}
