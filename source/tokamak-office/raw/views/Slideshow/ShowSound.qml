// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtMultimedia

// The sounds of a show: one that goes on until the next, and the short ones.
Item {
    function sound(file, loops) {
        player.stop()
        if (!file) return
        player.source = file
        player.loops = loops ? MediaPlayer.Infinite : 1
        player.play()
    }
    MediaPlayer { id: player; audioOutput: AudioOutput {} }
}
