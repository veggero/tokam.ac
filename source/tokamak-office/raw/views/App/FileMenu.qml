// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import org.kde.kirigami as Kirigami
import Office as Office

// The document's file: what the File button of the header opens.
Office.HidingMenu {
    id: menu

    required property DocumentActions actions
    readonly property var window: menu.actions.window

    component Entry: Office.MenuEntry { keyAction: (action as AppAction)?.key ?? "" }

    Menu {
        title: i18n("New")
        icon.name: "document-new"
        Entry { action: menu.actions.newText }
        Entry { action: menu.actions.newSheet }
        Entry { action: menu.actions.newSlides }
        MenuSeparator {}
        Entry { action: menu.actions.fromTemplate }
    }
    Entry { action: menu.actions.open }
    Menu {
        id: recent
        title: i18n("Open Recent")
        icon.name: "document-open-recent"
        enabled: recentFiles.count > 0
        // In an entry `menu` is the one it is in.
        function show(file) { menu.window.openFiles([file]) }
        Instantiator {
            id: recentFiles
            model: menu.visible ? Office.RecentFiles.entries.filter(f => f.found && f.url !== menu.actions.document?.file).slice(0, 12) : []
            delegate: MenuItem {
                required property var modelData
                text: modelData.name
                icon.name: Office.FileFormats.iconName(modelData.kind)
                onTriggered: recent.show(modelData.url)
                ToolTip.text: Office.Places.pathOf(modelData.url)
                ToolTip.visible: hovered
                ToolTip.delay: Kirigami.Units.toolTipDelay
            }
            onObjectAdded: (index, object) => recent.insertItem(index, object)
            onObjectRemoved: (index, object) => recent.removeItem(object)
        }
    }
    MenuSeparator {}
    Entry { action: menu.actions.save }
    Entry { action: menu.actions.saveAs }
    Entry { action: menu.actions.saveCopy }
    Entry { action: menu.actions.saveTemplate }
    Entry { action: menu.actions.rename }
    Entry { action: menu.actions.move }
    MenuSeparator {}
    Menu {
        title: i18n("Export")
        icon.name: "document-export"
        enabled: menu.actions.ready
        Entry { action: menu.actions.exportPdf }
        Entry { action: menu.actions.exportEpub; visible: action.enabled }
        Entry { action: menu.actions.exportPictures }
        Entry { action: menu.actions.exportWeb }
        Entry { action: menu.actions.exportPlain; visible: action.enabled }
    }
    Entry { action: menu.actions.printPreview }
    Entry { action: menu.actions.printOut }
    Entry { action: menu.actions.share; visible: Office.SystemInfo.shares }
    MenuSeparator {}
    Entry { action: menu.actions.versions }
    Entry { action: menu.actions.password }
    Entry { action: menu.actions.properties }
    MenuSeparator {}
    Entry { action: menu.actions.settings }
    Entry { action: menu.actions.shortcuts }
    Entry { action: menu.actions.about }
    MenuSeparator {}
    Entry { action: menu.actions.close }
    Entry { action: menu.actions.quit }
}
