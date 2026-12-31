// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtMultimedia

MediaPlayer {
    id: player
    audioOutput: AudioOutput {}
    function play(url) {
        player.stop()
        player.source = url
        player.play()
    }
}
