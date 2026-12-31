// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import Office as Office

// From one picture to another: `from` and `to` are items with a texture (an Image, a ShaderEffectSource),
// `transition` is LibreOffice's { type, subtype, direction, color }, `progress` goes from 0 to 1.
ShaderEffect {
    id: effect

    property var transition: ({})
    property var kind: Office.TransitionLooks.of(effect.transition)
    property Item from
    property Item to
    property real progress: 0
    readonly property real aspect: effect.width / Math.max(1, effect.height)
    readonly property vector4d look: effect.kind.look
    readonly property point way: effect.kind.way
    readonly property color tint: effect.kind.tint
    fragmentShader: effect.kind.shader
}
