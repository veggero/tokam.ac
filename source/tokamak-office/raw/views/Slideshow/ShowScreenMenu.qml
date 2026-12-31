// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQml.Models
import Office as Office

// The screen the slides are shown on.
Menu {
    id: root

    required property Item presenter

    Instantiator {
        model: root.presenter.displays
        Office.CheckEntry {
            required property var modelData
            text: modelData.name
            on: (root.presenter.settings.display ?? 0) === modelData.display
            onTriggered: root.presenter.setSettings({ display: modelData.display })
        }
        onObjectAdded: (index, object) => root.insertItem(index, object)
        onObjectRemoved: (index, object) => root.removeItem(object)
    }
    MenuSeparator {}
    Office.CheckEntry { text: i18n("In a Window"); on: root.presenter.settings.fullScreen === false; onTriggered: root.presenter.setSettings({ fullScreen: !on ? false : true }) }
}
