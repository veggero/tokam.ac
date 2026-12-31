// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Dialogs
import Office as Office

// A file dialog that opens in the folder a file was last picked in, unless
// told another, and makes the folder of what is picked the next one's.
// Listen to `picked`, not to accepted: remembering the folder moves
// currentFolder, which clears the dialog's own selection, so it is read here
// first, once.
FileDialog {
    id: root

    // Where it opens.
    property url startFolder: Office.LastFolder.folder

    // What was picked, as LastFolder.chosen reads it: one file, or several in
    // OpenFiles mode; `asked` as the dialog gave them.
    signal picked(var files, var asked)

    // Opens offering `name` in the folder it opens in; "" offers none.
    function offer(name) {
        root.selectedFile = name !== "" ? root.startFolder.toString().replace(/\/?$/, "/") + encodeURIComponent(name) : ""
        root.open()
    }

    onStartFolderChanged: Office.LastFolder.moveDialog(root, root.startFolder)
    // Before it first opens, there is no dialog of Qt's to move.
    Component.onCompleted: root.currentFolder = root.startFolder
    onAccepted: {
        const asked = root.fileMode === FileDialog.OpenFiles ? Array.from(root.selectedFiles) : [root.selectedFile]
        const files = asked.map(f => Office.LastFolder.chosen(f))
        if (files.length > 0) Office.LastFolder.remember(files[0])
        root.picked(files, asked)
    }
}
