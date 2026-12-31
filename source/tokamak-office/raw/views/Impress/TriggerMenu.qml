// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import Office as Office

// When the picked effects start: on a click, with or after the one before, or on a click of an object.
Menu {
    id: root

    required property var animations
    readonly property var first: root.animations.first
    title: i18nc("@title:menu when an effect starts", "Start")
    icon.name: "chronometer"

    Instantiator {
        model: root.animations.triggers
        delegate: MenuItem {
            required property var modelData
            text: modelData.text
            icon.name: modelData.icon
            font.bold: !!root.first && !root.first.object && root.first.trigger === modelData.id
            onTriggered: root.animations.start(modelData.id)
        }
        onObjectAdded: (index, object) => root.insertItem(index, object)
        onObjectRemoved: (index, object) => root.removeItem(object)
    }
    MenuSeparator {}
    Menu {
        id: objects
        title: i18nc("@title:menu an effect starts when an object is clicked", "On Click Of")
        icon.name: "input-mouse-click-left"
        Instantiator {
            model: root.animations.objects
            delegate: MenuItem {
                required property var modelData
                text: root.animations.objectName(modelData)
                font.bold: root.first?.object?.shape === modelData.shape
                onTriggered: root.animations.start("click", modelData.shape)
            }
            onObjectAdded: (index, object) => objects.insertItem(index, object)
            onObjectRemoved: (index, object) => objects.removeItem(object)
        }
    }
}
