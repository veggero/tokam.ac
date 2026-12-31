// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQml.Models
import Office as Office

// The custom shows to start, and the way to make them.
Menu {
    id: root

    required property Item presenter
    readonly property var shows: root.presenter?.customShows ?? []

    Instantiator {
        model: root.shows
        Office.MenuEntry {
            required property var modelData
            text: modelData.name
            icon.name: "media-playback-start"
            onTriggered: root.presenter.start({ custom: modelData.name })
        }
        onObjectAdded: (index, object) => root.insertItem(index, object)
        onObjectRemoved: (index, object) => root.removeItem(object)
    }
    MenuSeparator { visible: root.shows.length > 0; height: visible ? implicitHeight : 0 }
    Office.MenuEntry { text: i18n("Edit Custom Shows…"); icon.name: "document-edit"; onTriggered: root.presenter.editCustomShows() }
}
