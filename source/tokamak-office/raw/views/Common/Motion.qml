// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

pragma Singleton

import QtQuick
import org.kde.kirigami as Kirigami

// How the window moves: things arrive decelerating and leave accelerating,
// over Kirigami's durations, which are all zero when the system asks for no
// animation - then every transition built on these jumps.
QtObject {
    // Whether animations are off system-wide.
    readonly property bool reduced: Kirigami.Units.longDuration <= 0

    readonly property int enter: Easing.OutCubic
    readonly property int exit: Easing.InCubic

    // The easing for something appearing (`arriving`) or going away.
    function easing(arriving) { return arriving ? enter : exit }
}
