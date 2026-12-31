// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import Office as Office

// What points somewhere else: contents, notes, captions, sources.
Office.CommandRow {
    id: row

    required property Item writer

    Office.CommandMenuButton {
        command: "InsertMultiIndex"
        split: true
        labelled: true
        label: i18n("Table of Contents")
        run: () => row.writer.document.call("writer.insertContents", { title: i18n("Contents") })
        popup: Office.CommandMenu {
            commands: [{ command: "InsertMultiIndex", label: i18n("Table of Contents, Index or Bibliography…") }, { command: "EditCurIndex", label: i18n("Edit…") }, "", "UpdateCurIndex", "RemoveTableOf"]
        }
    }
    Office.CommandButton { command: "UpdateAllIndexes"; labelled: true; label: i18n("Update All") }
    Office.CommandSeparator {}
    Office.CommandButton { command: "InsertFootnote"; labelled: true; label: i18n("Footnote") }
    Office.CommandButton { command: "InsertEndnote"; labelled: true; label: i18n("Endnote") }
    Office.CommandButton { command: "FootnoteDialog"; label: i18n("Footnote and Endnote Settings") }
    Office.CommandSeparator {}
    Office.CommandButton { command: "InsertCaptionDialog"; labelled: true; label: i18n("Caption") }
    Office.CommandButton { command: "InsertReferenceField"; labelled: true; label: i18n("Cross-reference") }
    Office.CommandButton { command: "InsertBookmark"; labelled: true; label: i18n("Bookmark") }
    Office.CommandSeparator {}
    Office.CommandButton { command: "InsertIndexesEntry"; labelled: true; label: i18n("Index Entry") }
    Office.CommandButton { command: "InsertAuthoritiesEntry"; labelled: true; label: i18n("Citation") }
    Office.CommandSeparator {}
    Office.CommandButton { command: "ChapterNumberingDialog"; labelled: true; label: i18n("Heading Numbering") }
}
