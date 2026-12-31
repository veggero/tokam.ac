// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Window
import Office as Office

// What the window does with its documents, once: the File menu shows it, the
// keys run it and Find a command lists it.
QtObject {
    id: root

    // The window (Main), and the DocumentPage on show, or null.
    required property var window
    property var page: null
    readonly property var document: root.page?.document ?? null
    readonly property bool ready: root.document?.status === Office.OfficeDocument.Ready
    readonly property int kind: root.ready ? root.document.kind : Office.OfficeDocument.None
    readonly property bool hasPages: root.kind === Office.OfficeDocument.Text || root.kind === Office.OfficeDocument.Presentation

    component Documented: AppAction { enabled: root.ready }

    readonly property AppAction newText: AppAction {
        text: i18n("Text Document")
        fullName: i18n("New Text Document")
        icon.name: Office.FileFormats.iconName(Office.OfficeDocument.Text)
        keywords: "writer"
        onTriggered: root.window.create(Office.OfficeDocument.Text)
    }
    readonly property AppAction newSheet: AppAction {
        text: i18n("Spreadsheet")
        fullName: i18n("New Spreadsheet")
        icon.name: Office.FileFormats.iconName(Office.OfficeDocument.Spreadsheet)
        keywords: "calc"
        onTriggered: root.window.create(Office.OfficeDocument.Spreadsheet)
    }
    readonly property AppAction newSlides: AppAction {
        text: i18n("Presentation")
        fullName: i18n("New Presentation")
        icon.name: Office.FileFormats.iconName(Office.OfficeDocument.Presentation)
        keywords: "impress slides"
        onTriggered: root.window.create(Office.OfficeDocument.Presentation)
    }
    readonly property AppAction fromTemplate: AppAction {
        text: i18n("From Template…")
        fullName: i18n("New from Template…")
        icon.name: "document-new-from-template"
        onTriggered: root.window.showWelcome("templates")
    }
    readonly property AppAction newDocument: AppAction {
        text: i18n("New…")
        icon.name: "document-new"
        key: "document.new"
        keywords: i18nc("words Find a command finds the welcome screen by", "welcome home start recent")
        onTriggered: root.window.showWelcome("home")
    }
    readonly property AppAction open: AppAction {
        text: i18n("Open…")
        icon.name: "document-open"
        key: "document.open"
        onTriggered: root.window.chooseFile()
    }
    readonly property AppAction save: Documented {
        text: i18n("Save")
        icon.name: "document-save"
        key: "document.save"
        onTriggered: root.page.session.save()
    }
    readonly property AppAction saveAs: Documented {
        text: i18n("Save As…")
        icon.name: "document-save-as"
        key: "document.saveAs"
        onTriggered: root.page.chooseSave(false)
    }
    readonly property AppAction saveCopy: Documented {
        text: i18n("Save a Copy…")
        icon.name: "edit-copy"
        onTriggered: root.page.chooseSave(true)
    }
    readonly property AppAction saveTemplate: Documented {
        text: i18n("Save as Template…")
        icon.name: "document-save-as-template"
        onTriggered: root.page.askTemplateName()
    }
    readonly property AppAction rename: Documented {
        text: i18n("Rename…")
        icon.name: "edit-rename"
        enabled: root.ready && String(root.document.file) !== "" && !root.page.session.readOnly
        onTriggered: root.page.askName()
    }
    readonly property AppAction move: Documented {
        text: i18n("Move…")
        icon.name: "edit-move"
        enabled: root.rename.enabled
        onTriggered: root.page.chooseFolder()
    }
    readonly property AppAction exportPdf: Documented {
        text: i18n("PDF…")
        fullName: i18n("Export as PDF…")
        icon.name: "application-pdf"
        key: "document.export"
        onTriggered: root.page.output.exportPdf()
    }
    readonly property AppAction exportEpub: Documented {
        text: i18n("EPUB…")
        fullName: i18n("Export as EPUB…")
        icon.name: "application-epub+zip"
        keywords: i18nc("words Find a command finds EPUB export by", "ebook book reader")
        enabled: root.kind === Office.OfficeDocument.Text
        onTriggered: root.page.output.exportAs("epub")
    }
    readonly property AppAction exportPictures: Documented {
        text: i18n("Pictures…")
        fullName: i18n("Export as Pictures…")
        icon.name: "image-x-generic"
        keywords: "png svg jpeg"
        onTriggered: root.page.output.exportPictures()
    }
    readonly property AppAction exportWeb: Documented {
        text: i18n("Web Page…")
        fullName: i18n("Export as Web Page…")
        icon.name: "text-html"
        keywords: "html"
        onTriggered: root.page.output.exportAs(root.kind === Office.OfficeDocument.Presentation ? "xhtml" : "html")
    }
    readonly property AppAction exportPlain: Documented {
        text: root.kind === Office.OfficeDocument.Spreadsheet ? i18n("Comma-Separated Values…") : i18n("Plain Text…")
        fullName: root.kind === Office.OfficeDocument.Spreadsheet ? i18n("Export as Comma-Separated Values…") : i18n("Export as Plain Text…")
        icon.name: root.kind === Office.OfficeDocument.Spreadsheet ? "text-csv" : "text-plain"
        keywords: "csv txt"
        enabled: root.kind === Office.OfficeDocument.Spreadsheet || root.kind === Office.OfficeDocument.Text
        onTriggered: root.page.output.exportAs(root.kind === Office.OfficeDocument.Spreadsheet ? "csv" : "txt")
    }
    readonly property AppAction printPreview: Documented {
        text: i18n("Print Preview")
        icon.name: "document-print-preview"
        onTriggered: root.page.output.preview()
    }
    readonly property AppAction printOut: Documented {
        text: i18n("Print…")
        icon.name: "document-print"
        key: "document.print"
        onTriggered: root.page.output.printOut()
    }
    readonly property AppAction share: Documented {
        text: i18n("Share…")
        icon.name: "document-share"
        keywords: i18nc("words Find a command finds sharing by", "send email phone")
        enabled: root.ready && Office.SystemInfo.shares
        onTriggered: root.page.output.share()
    }
    readonly property AppAction versions: Documented {
        text: i18n("Versions…")
        icon.name: "view-history"
        enabled: root.ready && String(root.document.file) !== ""
        onTriggered: root.page.showVersions()
    }
    readonly property AppAction password: Documented {
        text: i18n("Password…")
        icon.name: "document-encrypt"
        keywords: i18nc("words Find a command finds the password by", "protect encrypt lock")
        onTriggered: root.page.askNewPassword()
    }
    readonly property AppAction properties: Documented {
        text: i18n("Properties…")
        fullName: i18n("Document Properties…")
        icon.name: "document-properties"
        onTriggered: root.page.showProperties()
    }
    readonly property AppAction close: AppAction {
        text: i18n("Close")
        icon.name: "document-close"
        key: "document.close"
        enabled: !!root.page
        onTriggered: root.window.closeDocument(root.page)
    }
    readonly property AppAction next: AppAction {
        text: i18n("Next Open Document")
        icon.name: "go-next"
        key: "document.next"
        enabled: root.window.pages.length > 1
        onTriggered: root.window.showNext(1)
    }
    readonly property AppAction previous: AppAction {
        text: i18n("Previous Open Document")
        icon.name: "go-previous"
        key: "document.previous"
        enabled: root.window.pages.length > 1
        onTriggered: root.window.showNext(-1)
    }
    readonly property AppAction fullScreen: AppAction {
        text: i18n("Full Screen")
        icon.name: "view-fullscreen"
        key: "app.fullScreen"
        onTriggered: root.window.toggleFullScreen()
    }
    readonly property AppAction settings: AppAction {
        text: i18n("Settings…")
        icon.name: "configure"
        key: "app.settings"
        keywords: i18nc("words Find a command finds the settings by", "options preferences")
        onTriggered: root.window.showSettings("")
    }
    readonly property AppAction shortcuts: AppAction {
        text: i18n("Keyboard Shortcuts…")
        icon.name: "configure-shortcuts"
        onTriggered: root.window.showSettings("shortcuts")
    }
    readonly property AppAction about: AppAction {
        text: i18n("About Tokamak Office")
        icon.name: "help-about"
        onTriggered: root.window.showWelcome("about")
    }
    readonly property AppAction quit: AppAction {
        text: i18n("Quit")
        icon.name: "application-exit"
        key: "app.quit"
        onTriggered: root.window.close()
    }

    readonly property list<AppAction> all: [newText, newSheet, newSlides, fromTemplate, newDocument, open, save, saveAs, saveCopy, saveTemplate, rename, move,
        exportPdf, exportEpub, exportPictures, exportWeb, exportPlain, printPreview, printOut, share, versions, password, properties,
        close, next, previous, fullScreen, settings, shortcuts, about, quit]
}
