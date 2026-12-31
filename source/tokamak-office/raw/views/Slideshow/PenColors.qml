// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

pragma Singleton

import QtQuick

// The colours of the pen that draws on a slide show.
QtObject {
    readonly property var all: [
        { name: i18nc("@item a color", "Red"), color: "#e01b24" }, { name: i18nc("@item a color", "Orange"), color: "#ff7800" }, { name: i18nc("@item a color", "Yellow"), color: "#f6d32d" },
        { name: i18nc("@item a color", "Green"), color: "#2ec27e" }, { name: i18nc("@item a color", "Blue"), color: "#3584e4" }, { name: i18nc("@item a color", "Black"), color: "#000000" }, { name: i18nc("@item a color", "White"), color: "#ffffff" }
    ]
}
