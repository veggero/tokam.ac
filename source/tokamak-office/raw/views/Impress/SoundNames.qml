// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

pragma Singleton

import QtQuick

// What the sound of a transition or an effect is called.
QtObject {
    function of(sound, sounds) {
        if (sound === null || sound === undefined) return i18nc("@info several values that differ", "Mixed")
        if (sound === "") return i18n("No Sound")
        if (sound === "stop") return i18n("Stop the One Before")
        const known = sounds.find(one => one.url === sound)
        const name = known ? known.name.replace(/[-_]/g, " ").replace(/(\D)(\d+)$/, "$1 $2") : decodeURIComponent(sound.split("/").pop()).replace(/\.\w+$/, "")
        return name.charAt(0).toUpperCase() + name.slice(1)
    }
}
