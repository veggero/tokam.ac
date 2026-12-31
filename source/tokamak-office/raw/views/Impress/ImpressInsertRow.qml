// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import Office as Office

// What goes on a slide.
Office.CommandRow {
    id: row

    required property Item impress

    Office.NewSlideButton { slides: row.impress.slides }
    Office.CommandButton { property bool shown: !row.impress.slides.masters; command: "DuplicatePage"; labelled: true; label: i18nc("@action:button a slide", "Duplicate"); tip: i18n("Duplicate Slide") }
    Office.CommandSeparator {}
    Office.CommandButton { command: "Text"; labelled: true; label: i18nc("@action:button a box of text", "Text"); tip: i18n("Draw a box of text (F2)") }
    Office.CommandMenuButton { command: "BasicShapes"; labelled: true; label: i18nc("@action:button", "Shape"); tip: i18n("Draw a shape"); popup: Office.ShapeGallery {} }
    Office.CommandMenuButton { command: "ConnectorLine"; labelled: true; tip: i18n("Draw a line that holds to shapes and follows them"); label: i18nc("@action:button", "Connector"); popup: Office.ShapeGallery { categories: ["connectors"] } }
    Office.CommandSeparator {}
    Office.PictureButton { label: i18nc("@action:button", "Image") }
    Office.MediaButton {}
    Office.CommandMenuButton { command: "InsertTable"; labelled: true; label: i18n("Table"); popup: Office.TablePicker {} }
    Office.CommandButton { command: "InsertObjectChart"; labelled: true; label: i18n("Chart") }
    Office.CommandButton { command: "InsertObjectStarMath"; labelled: true; label: i18n("Formula") }
    Office.CommandSeparator {}
    Office.CommandButton { command: "HyperlinkDialog"; labelled: true; label: i18n("Link") }
    Office.CommandMenuButton {
        command: "InsertDateFieldVar"
        iconName: "text-field"
        labelled: true
        label: i18nc("@action:button a page number, a date… kept up to date", "Field")
        tip: i18n("Words LibreOffice keeps up to date")
        popup: Office.CommandMenu {
            commands: [{ command: "InsertPageField", label: i18nc("@action:inmenu a field", "Slide Number") }, { command: "InsertPagesField", label: i18nc("@action:inmenu a field", "Number of Slides") }, { command: "InsertPageTitleField", label: i18nc("@action:inmenu a field", "Slide Title") }, "",
                { command: "InsertDateFieldVar", label: i18nc("@action:inmenu a field", "Today’s Date") }, { command: "InsertDateFieldFix", label: i18nc("@action:inmenu a field", "This Date") }, { command: "InsertTimeFieldVar", label: i18nc("@action:inmenu a field", "Time Now") }, { command: "InsertTimeFieldFix", label: i18nc("@action:inmenu a field", "This Time") }, "",
                { command: "InsertAuthorField", icon: ({ name: "" }) }, "InsertFileField"]
        }
    }
    Office.CommandSeparator {}
    Office.CommandButton { command: "InsertAnnotation"; labelled: true; label: i18n("Comment") }
    Office.CommandButton { command: "InsertSymbol"; labelled: true; label: i18n("Special Character") }
    Office.CommandMenuButton {
        command: "InsertObject"
        labelled: true
        label: i18nc("@action:button more kinds of things to insert", "More")
        iconName: "insert-more-mark"
        popup: Office.CommandMenu { commands: [{ command: "FontworkGalleryFloater", label: i18n("Fontwork…") }, "InsertQrCode", "InsertSignatureLine", { command: "InsertObject", label: i18n("Object…") }, "", "PhotoAlbumDialog", "ImportSlideFromFile", "ExpandPage", "SummaryPage", "HeaderAndFooter"] }
    }
}
