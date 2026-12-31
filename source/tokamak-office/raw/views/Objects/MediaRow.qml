// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import Office as Office

// The commands of the video or the sound selected.
Office.CommandRow {
    id: row

    Office.ObjectLook { id: look; active: row.visible }

    Office.ToggleButton { text: i18nc("@action:button a video starts over at its end", "Repeat"); icon.name: "media-playlist-repeat"; on: look.now.Loop ?? false; onClicked: look.set({ Loop: !on }, text); ToolTip.text: i18n("Start over at the end") }
    Office.ToggleButton { text: i18nc("@action:button a video without sound", "Mute"); icon.name: "audio-volume-muted"; on: look.now.Mute ?? false; onClicked: look.set({ Mute: !on }, text); ToolTip.text: i18n("Play without its sound") }
    Office.CommandSeparator {}
    Office.ArrangeButton {}
    Office.AlignButton {}
    Office.CommandSeparator {}
    Office.CommandButton { command: "ObjectTitleDescription"; labelled: true; icon.name: "preferences-desktop-accessibility-symbolic"; label: i18nc("@action:button what the picture says for people who do not see it", "Alt Text…") }
    Office.CommandButton { command: "TransformDialog"; labelled: true; label: i18nc("@action:button", "Position and Size…") }
}
