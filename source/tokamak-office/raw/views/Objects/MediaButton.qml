// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import Office as Office

// Puts a video or a sound of a file in the document.
Office.CommandButton {
    id: button
    command: "InsertAVMedia"
    labelled: true
    label: i18nc("@action:button a video or a sound", "Media")
    run: () => chooser.open()

    Office.FileChooser {
        id: chooser
        title: i18nc("@title:window", "Insert Media")
        nameFilters: [i18n("Videos and sounds (%1)", "*.mp4 *.m4v *.webm *.mkv *.mov *.avi *.ogv *.mpg *.mpeg *.mp3 *.m4a *.ogg *.oga *.opus *.flac *.wav *.aac"), i18n("All files (%1)", "*")]
        // Kept in the document itself, as a picture is: a mere link breaks as soon as either file is moved or sent.
        onPicked: (files) => Office.Editing.editor.run("InsertAVMedia", { URL: String(files[0]), IsLink: false })
    }
}
