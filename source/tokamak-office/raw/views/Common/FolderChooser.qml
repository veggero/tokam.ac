// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Dialogs
import Office as Office

// A folder dialog that says what the folder is for in its title and takes it
// with "Use This Folder", where a bare one says "Open" and nothing else. It
// opens in the folder a file was last picked in, unless told another.
FolderDialog {
    id: root

    // Where it opens.
    property url startFolder: Office.LastFolder.folder

    acceptLabel: i18nc("@action:button in a folder chooser", "Use This Folder")
    // Qt's own dialog selects the first folder inside the one it shows, or
    // none in a folder with none inside, and "Use This Folder" then took
    // that folder (a "Proxy" folder the app had made) or closed without a
    // word. The folder shown is the one used, until one inside it is clicked:
    // as it opens too, which moves it nowhere when it opens where the app was
    // started (the home folder).
    readonly property bool ownDialog: (root.options & FolderDialog.DontUseNativeDialog) || !Office.LastFolder.nativeDialogs
    function takeShown() {
        if (root.ownDialog) root.selectedFolder = root.currentFolder
    }
    onCurrentFolderChanged: root.takeShown()
    onVisibleChanged: if (root.visible) root.takeShown()
    onStartFolderChanged: Office.LastFolder.moveDialog(root, root.startFolder)
    // Before it first opens, there is no dialog of Qt's to move.
    Component.onCompleted: root.currentFolder = root.startFolder
}
