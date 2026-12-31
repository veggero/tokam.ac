// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import org.kde.layershell as LayerShell

// What stage.sh has behind the window: what is translucent shows it.
Window {
    visible: true
    width: Screen.width
    height: Screen.height
    LayerShell.Window.layer: LayerShell.Window.LayerBackground
    LayerShell.Window.exclusionZone: -1
    LayerShell.Window.anchors: LayerShell.Window.AnchorTop | LayerShell.Window.AnchorLeft | LayerShell.Window.AnchorRight | LayerShell.Window.AnchorBottom
    Image {
        anchors.fill: parent
        source: "file://" + Qt.application.arguments[Qt.application.arguments.length - 1]
        fillMode: Image.PreserveAspectCrop
    }
}
