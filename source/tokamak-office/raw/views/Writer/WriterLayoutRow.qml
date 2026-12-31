// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import Office as Office

// The page and how the text runs on it.
Office.CommandRow {
    id: row

    required property Item writer
    readonly property var page: row.writer.page

    Office.PageSizeButton { page: row.writer.page; onAsked: (values, title) => row.writer.setPage(values, title) }
    Office.PageOrientationButton { page: row.writer.page; onAsked: (values, title) => row.writer.setPage(values, title) }
    Office.PageMarginsButton { page: row.writer.page; onAsked: (values, title) => row.writer.setPage(values, title) }
    Office.CommandMenuButton {
        command: "FormatColumns"
        label: i18nc("@action:button of a page", "Columns")
        labelled: true
        popup: Menu {
            Repeater {
                model: [i18nc("columns of text", "One"), i18nc("columns of text", "Two"), i18nc("columns of text", "Three"), i18nc("columns of text", "Four")]
                Office.CheckEntry {
                    required property int index
                    required property string modelData
                    text: modelData
                    on: (row.page.columns ?? 1) === index + 1
                    onTriggered: row.writer.setPage({}, i18n("Columns"), { count: index + 1, gap: 500 })
                }
            }
            MenuSeparator {}
            Office.CommandEntry { command: "FormatColumns"; label: i18n("Other…") }
        }
    }
    Office.CommandSeparator {}
    Office.CommandMenuButton {
        command: "InsertBreak"
        label: i18nc("@action:button a break of the text", "Break")
        labelled: true
        popup: Office.CommandMenu { commands: ["InsertPagebreak", "InsertColumnBreak", "InsertLinebreak", "", "InsertBreak"] }
    }
    Office.CommandButton { command: "InsertSection"; labelled: true; label: i18n("Section") }
    Office.CommandButton { command: "LineNumberingDialog"; labelled: true; label: i18n("Line Numbers") }
    Office.CommandSeparator {}
    Office.CommandButton { command: "TitlePageDialog"; labelled: true; label: i18n("Title Page") }
    Office.CommandButton { command: "Watermark"; labelled: true; label: i18n("Watermark") }
    Office.CommandButton { command: "PageDialog"; labelled: true; label: i18n("Page Style…") }
}
