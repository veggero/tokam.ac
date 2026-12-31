// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import Office as Office

// What goes in the text.
Office.CommandRow {
    id: row

    required property Item writer

    Office.CommandMenuButton { command: "InsertTable"; labelled: true; label: i18n("Table"); popup: Office.TablePicker { onPicked: row.writer.document.call("writer.enterTable") } }
    Office.PictureButton {}
    Office.CommandButton { command: "InsertObjectChart"; labelled: true; label: i18n("Chart") }
    Office.CommandButton { command: "DrawText"; labelled: true; label: i18n("Text Box") }
    Office.CommandMenuButton { command: "BasicShapes"; labelled: true; label: i18nc("@action:button", "Shapes"); tip: i18n("Draw a shape"); popup: Office.ShapeGallery {} }
    Office.CommandSeparator {}
    Office.CommandButton { command: "HyperlinkDialog"; labelled: true; label: i18n("Link") }
    Office.CommandButton { command: "InsertBookmark"; label: i18n("Bookmark") }
    Office.CommandButton { labelled: true; command: "InsertAnnotation"; label: i18n("Comment") }
    Office.CommandSeparator {}
    Office.CommandMenuButton {
        command: "InsertPagebreak"
        split: true
        labelled: true
        label: i18n("Page Break")
        popup: Office.CommandMenu { commands: ["InsertPagebreak", "InsertColumnBreak", "InsertLinebreak", "", "InsertBreak"] }
    }
    Office.CommandMenuButton {
        command: "InsertPageHeader"
        label: i18n("Header and Footer")
        labelled: true
        popup: Menu {
            Office.CheckEntry { text: i18nc("@option:check of a page", "Header"); on: row.writer.page.header ?? false; onTriggered: row.writer.setPage({ HeaderIsOn: !on }, text) }
            Office.CheckEntry { text: i18nc("@option:check of a page", "Footer"); on: row.writer.page.footer ?? false; onTriggered: row.writer.setPage({ FooterIsOn: !on }, text) }
            MenuSeparator {}
            Office.CommandEntry { command: "PageNumberWizard"; label: i18n("Page Numbers…") }
        }
    }
    Office.CommandMenuButton {
        command: "InsertFieldCtrl"
        labelled: true
        label: i18nc("@action:button a page number, a date… kept up to date", "Field")
        popup: Office.CommandMenu {
            commands: ["InsertPageNumberField", "InsertPageCountField", "InsertDateField", "InsertTimeField", "InsertTitleField", "InsertAuthorField", "InsertTopicField", "", "InsertFieldCtrl"]
        }
    }
    Office.CommandSeparator {}
    Office.CommandButton { command: "InsertSymbol"; labelled: true; label: i18n("Special Character") }
    Office.CommandButton { command: "InsertObjectStarMath"; labelled: true; label: i18n("Formula") }
    Office.CommandMenuButton {
        command: "InsertFrame"
        labelled: true
        label: i18nc("@action:button more kinds of things to insert", "More")
        iconName: "insert-more-mark"
        popup: Office.CommandMenu {
            commands: ["InsertFrame", "InsertSection", "InsertHorizontalLine", "", "InsertNonBreakingSpace", "InsertHardHyphen", "InsertSoftHyphen", "InsertNarrowNobreakSpace",
                "", "FontworkGalleryFloater", "InsertQrCode", "InsertSignatureLine", "InsertObject", "InsertEnvelope", "", "InsertDoc"]
        }
    }
    Office.CommandMenuButton {
        command: "InsertContentControl"
        labelled: true
        label: i18nc("@action:button things a reader fills in", "Form")
        iconName: "view-form"
        popup: Office.CommandMenu {
            commands: ["InsertContentControl", "InsertPlainTextContentControl", "InsertCheckboxContentControl", "InsertDropdownContentControl", "InsertComboBoxContentControl", "InsertDateContentControl", "InsertPictureContentControl", "", "ContentControlProperties"]
        }
    }
}
