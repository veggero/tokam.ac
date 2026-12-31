// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Dialogs
import org.kde.kirigami as Kirigami
import Office as Office

// What leaves the application: the document as a file of another kind, on
// paper, as pictures, or handed to another program. Its dialogs are made as
// they are asked for.
Item {
    id: root

    required property Office.OfficeDocument document
    required property Office.DocumentSession session

    // The page or the slide on show, from 1; 0 where there is no such thing.
    function currentPage() {
        if (root.document.kind === Office.OfficeDocument.Presentation) return root.document.part + 1
        return root.document.kind === Office.OfficeDocument.Text ? Number(/\d+/.exec(String(root.document.state("StatePageNumber") ?? ""))?.[0] ?? 0) : 0
    }

    component OutputDialog: Office.DialogLoader { host: root }

    Office.DocumentPages {
        id: output
        document: root.document
    }

    // ---- files

    function exportPdf() { pdfDialog.load().ask(root.currentPage()) }
    OutputDialog {
        id: pdfDialog
        sourceComponent: PdfDialog {
            document: root.document
            onExportRequested: (options) => root.askWhere("pdf", output.pdfOptions(options))
        }
    }
    OutputDialog {
        id: csvDialog
        sourceComponent: CsvDialog {
            document: root.document
            onExportRequested: (options) => root.askWhere("csv", options)
        }
    }
    function exportAs(format) {
        if (format === "csv") csvDialog.load().open()
        else root.askWhere(format, "")
    }

    readonly property var names: ({
        pdf: i18n("PDF Document"), epub: i18n("EPUB Book"), html: i18n("Web Page"), xhtml: i18n("Web Page"), csv: i18n("Comma-Separated Values"),
        txt: i18n("Plain Text"), png: i18n("PNG Picture"), jpg: i18n("JPEG Picture"), svg: i18n("SVG Picture")
    })
    function askWhere(format, options, then) {
        where.format = format
        where.filterOptions = options
        where.then = then ?? null
        where.offer(root.document.name + "." + format)
    }
    Office.FileChooser {
        id: where
        property string format
        property string filterOptions
        // What is done with the file chosen, rather than an export of LibreOffice's.
        property var then: null
        title: i18nc("@title:window", "Export “%1”", root.document.name)
        fileMode: FileDialog.SaveFile
        nameFilters: [(root.names[where.format] ?? "") + " (*." + where.format + ")"]
        onPicked: (files) => {
            const file = String(files[0]).endsWith("." + where.format) ? files[0] : files[0] + "." + where.format
            if (where.then) where.then(file)
            else root.session.exportTo(file, where.format, where.filterOptions)
        }
    }

    function exportPictures() { picturesDialog.load().ask(root.currentPage()) }
    OutputDialog {
        id: picturesDialog
        sourceComponent: PicturesDialog {
            document: root.document
            pages: output
            onExportRequested: (format, dpi, range) => root.askWhere(format, "", (file) => output.savePictures(file, format, dpi, range))
        }
    }

    // ---- paper

    function printOut() { output.print(root.Window.window, root.currentPage()) }
    function preview() { previewDialog.load().open() }
    OutputDialog {
        id: previewDialog
        sourceComponent: PrintPreview {
            document: root.document
            pages: output
            onPrintRequested: root.printOut()
        }
    }

    // ---- others

    function share() { shareDialog.load().open() }
    OutputDialog {
        id: shareDialog
        sourceComponent: ShareDialog {
            document: root.document
            pages: output
        }
    }
}
