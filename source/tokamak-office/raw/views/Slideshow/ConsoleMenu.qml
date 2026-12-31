// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQml.Models
import Office as Office

// Where the presenter's console is.
Menu {
    id: root

    required property Item presenter

    Instantiator {
        model: root.presenter.consoleModes
        Office.CheckEntry {
            required property var modelData
            text: modelData.name
            on: root.presenter.consoleMode === modelData.mode
            onTriggered: root.presenter.consoleMode = modelData.mode
        }
        onObjectAdded: (index, object) => root.insertItem(index, object)
        onObjectRemoved: (index, object) => root.removeItem(object)
    }
}
