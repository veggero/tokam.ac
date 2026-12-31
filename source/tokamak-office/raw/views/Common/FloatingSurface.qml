// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import org.kde.kirigami as Kirigami

// What lies over the document: the find bar, a comment.
Kirigami.ShadowedRectangle {
    id: root
    property bool lifted: true

    Kirigami.Theme.colorSet: Kirigami.Theme.Window
    Kirigami.Theme.inherit: false
    color: Kirigami.Theme.backgroundColor
    radius: Kirigami.Units.cornerRadius
    border.width: 1
    readonly property color outline: Kirigami.ColorUtils.linearInterpolation(Kirigami.Theme.backgroundColor, Kirigami.Theme.textColor, Kirigami.Theme.frameContrast)
    border.color: root.outline
    shadow.size: root.lifted ? 14 : 0
    shadow.yOffset: 2
    shadow.color: Qt.rgba(0, 0, 0, 0.18)
}
