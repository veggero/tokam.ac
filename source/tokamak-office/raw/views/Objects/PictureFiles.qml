// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick.Dialogs
import Office as Office

// Pictures from files: several at once, where LibreOffice takes one.
Office.FileChooser {
    id: root

    required property Office.OfficeDocument document
    // Instead of the one selected, in a text; LibreOffice asks by itself in the others.
    property bool replacing: false
    required property var place

    function insert() { root.choose(false) }
    function replace() { root.choose(true) }
    function choose(replacing) {
        root.replacing = replacing
        root.open()
    }

    title: root.replacing ? i18nc("@title:window", "Replace Picture") : i18nc("@title:window", "Insert Picture")
    fileMode: root.replacing ? FileDialog.OpenFile : FileDialog.OpenFiles
    nameFilters: [i18n("Pictures (%1)", "*.png *.jpg *.jpeg *.webp *.gif *.svg *.svgz *.bmp *.tif *.tiff *.emf *.wmf *.pdf *.eps"), i18n("All files (%1)", "*")]
    onPicked: (files) => {
        if (root.replacing) root.document.call("writer.replacePicture", { url: String(files[0]), title: root.title })
        else for (const file of files) root.place(String(file))
    }
}
