// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtCore
import QtQuick
import QtQuick.Dialogs
import Office as Office

// The desktop's file dialog, for what LibreOffice needs a file or a folder for: a dialog's Browse button, a
// document to compare with, a sound.
Item {
    id: root

    required property Office.OfficeDocument document
    property var asked: null

    Connections {
        target: root.document
        function onFileAsked(what) {
            root.asked = what
            // LibreOffice's own first choice, which says nothing.
            const first = [StandardPaths.HomeLocation, StandardPaths.DocumentsLocation].some(at => String(StandardPaths.writableLocation(at)) === String(what.start).replace(/\/$/, ""))
            const start = what.start && !first ? what.start : Office.LastFolder.folder
            if (what.folder) {
                folders.title = what.title
                folders.startFolder = start
                return folders.open()
            }
            files.title = what.title
            files.startFolder = start
            files.fileMode = what.save ? FileDialog.SaveFile : what.several ? FileDialog.OpenFiles : FileDialog.OpenFile
            // Named by LibreOffice, "*.jpg;*.png", and all of them "*.*".
            files.nameFilters = what.filters.map(f => `${f[0].replace(/ *\([^()]*\*[^()]*\)$/, "").replace(/^<(.*)>$/, "$1")} (${f[1].replace(/;/g, " ").replace("*.*", "*") || "*"})`)
            files.selectedNameFilter.index = Math.min(what.filter, what.filters.length - 1)
            files.defaultSuffix = what.save ? /\*\.([\w.]+)/.exec(what.filters[what.filter]?.[1] ?? "")?.[1] ?? "" : ""
            what.save ? files.offer(what.name) : files.open()
        }
    }

    function answer(chosen, filter) {
        root.document.chooseFile(root.asked.id, chosen, filter)
        root.asked = null
    }

    Office.FileChooser {
        id: files
        onPicked: (chosen) => root.answer(chosen, files.selectedNameFilter.index)
        onRejected: root.answer([], -1)
    }
    Office.FolderChooser {
        id: folders
        onAccepted: { Office.LastFolder.rememberFolder(folders.selectedFolder); root.answer([folders.selectedFolder], -1) }
        onRejected: root.answer([], -1)
    }
}
