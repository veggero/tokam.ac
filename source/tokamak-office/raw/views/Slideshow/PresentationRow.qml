// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import Office as Office

// Starting the slide show, and how it is to go.
Office.CommandRow {
    id: row

    readonly property Item presenter: Office.Editing.editor?.kindEditor?.presenter ?? null
    readonly property var settings: row.presenter?.settings ?? {}
    readonly property Office.OfficeDocument document: Office.Editing.document
    // The slides picked in the list of them.
    readonly property var slides: Office.Editing.editor?.kindEditor?.selectedSlides ?? [row.document?.part ?? 0]
    readonly property bool hidden: row.presenter?.hiddenSlides[row.document?.part ?? 0] ?? false

    component Command: Office.ToggleButton {
        property string tip
        property string keyAction
        display: AbstractButton.TextBesideIcon
        ToolTip.text: keyAction ? Office.Keymap.tip(tip || text, keyAction) : tip || text
    }
    component Under: Office.CommandMenuButton { command: ""; labelled: true }

    Command { text: i18n("From the Beginning"); icon.name: "media-playback-start"; keyAction: "slides.present"; onClicked: row.presenter.start() }
    Command { text: i18n("From This Slide"); icon.name: "media-seek-forward"; keyAction: "slides.presentHere"; onClicked: row.presenter.start({ slide: row.document.part }) }
    Under {
        label: i18n("Custom Shows")
        tip: i18n("Shows of some of the slides, in an order of their own")
        iconName: "view-media-playlist"
        popup: Office.CustomShowsMenu { presenter: row.presenter }
    }
    Office.CommandSeparator {}
    Command {
        text: i18n("Hide Slide")
        tip: row.hidden ? i18n("Show the slide in the slide show again") : i18n("Leave the slide out of the slide show")
        icon.name: "view-hidden"
        on: row.hidden
        onClicked: row.presenter.hide(row.slides, !row.hidden)
    }
    Command { text: i18n("Rehearse Timings"); tip: i18n("Go through the show to say how long each slide stays"); icon.name: "chronometer"; onClicked: row.presenter.start({ rehearse: true }) }
    Command {
        text: i18n("Use Timings")
        tip: i18n("Slides that have a time go on to the next by themselves")
        icon.name: "media-playlist-play"
        on: !row.settings.manual
        onClicked: row.presenter.setSettings({ manual: !row.settings.manual })
    }
    Command {
        text: i18n("Repeat")
        tip: i18n("Start over after the last slide, until the show is ended")
        icon.name: "media-playlist-repeat"
        on: !!row.settings.endless
        onClicked: row.presenter.setSettings({ endless: !row.settings.endless })
    }
    Office.CommandSeparator {}
    Under {
        label: i18n("Screen")
        tip: i18n("Where the slides are shown")
        iconName: "video-display"
        popup: Office.ShowScreenMenu { presenter: row.presenter }
    }
    Under {
        label: i18n("Presenter Console")
        tip: i18n("The notes, the next slide and the time, for the one who presents")
        iconName: "view-presentation"
        popup: Office.ConsoleMenu { presenter: row.presenter }
    }
    Office.CommandSeparator {}
    Command { text: i18n("Settings"); tip: i18n("Slide show settings"); icon.name: "configure"; onClicked: row.presenter.editSettings() }
}
