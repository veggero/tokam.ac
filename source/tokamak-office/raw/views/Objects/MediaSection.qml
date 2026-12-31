// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import Office as Office

// How the videos and the sounds selected play.
Office.PanelSection {
    id: section

    required property Office.ObjectLook look
    title: i18nc("@title:group how a video plays", "Playing")
    name: "object.media"

    Office.ObjectSwitch { look: section.look; name: "Loop"; text: i18nc("@option:check a video starts over at its end", "Repeat") }
    Office.ObjectSwitch { look: section.look; name: "Mute"; text: i18nc("@option:check a video without sound", "Mute") }
    Office.SettingRow {
        label: i18nc("@label how loud", "Volume")
        Office.ObjectNumber { look: section.look; name: "VolumeDB"; unit: "dB"; least: -40; most: 0; title: i18nc("@action:undo", "Volume") }
    }
}
