// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import Office as Office

// What a right click offers during a slide show.
Menu {
    id: root

    required property Item presenter
    readonly property Office.SlideShow show: root.presenter.show
    readonly property Office.ShowTools tools: root.presenter.tools

    Office.MenuEntry { text: i18n("Next"); keyAction: "show.next"; icon.name: "go-next"; onTriggered: root.show.next() }
    Office.MenuEntry { text: i18n("Previous"); keyAction: "show.previous"; icon.name: "go-previous"; onTriggered: root.show.previous() }
    Office.MenuEntry { text: i18n("First Slide"); keyAction: "show.first"; icon.name: "go-first"; onTriggered: root.show.toFirst() }
    Office.MenuEntry { text: i18n("Last Slide"); keyAction: "show.last"; icon.name: "go-last"; onTriggered: root.show.toLast() }
    Office.MenuEntry { text: i18n("All Slides"); keyAction: "show.list"; icon.name: "view-grid"; onTriggered: root.presenter.listing = true }
    MenuSeparator {}
    Office.CheckEntry { text: i18n("Laser Pointer"); keyAction: "show.laser"; icon.name: "crosshairs"; on: root.tools.tool === "laser"; onTriggered: root.tools.pick("laser") }
    Office.CheckEntry { text: i18n("Pen"); keyAction: "show.pen"; icon.name: "draw-freehand"; on: root.tools.tool === "pen"; onTriggered: root.tools.pick("pen") }
    Office.CheckEntry { text: i18n("Eraser"); keyAction: "show.eraser"; icon.name: "draw-eraser"; on: root.tools.tool === "eraser"; onTriggered: root.tools.pick("eraser") }
    Menu {
        title: i18n("Pen Color")
        icon.name: "format-stroke-color"
        Repeater {
            model: Office.PenColors.all
            Office.CheckEntry {
                required property var modelData
                text: modelData.name
                on: Qt.colorEqual(root.tools.color, modelData.color)
                onTriggered: { root.presenter.kept.penColor = modelData.color; root.tools.tool = "pen" }
            }
        }
    }
    Office.MenuEntry { text: i18n("Erase All Drawings"); keyAction: "show.clear"; icon.name: "edit-clear-all"; enabled: root.tools.here.length > 0; onTriggered: root.tools.clear() }
    MenuSeparator {}
    Office.CheckEntry { text: i18n("Black Screen"); keyAction: "show.black"; icon.name: "video-display"; on: root.show.blank.a > 0 && root.show.blank.r === 0; onTriggered: root.presenter.blank("black") }
    Office.CheckEntry { text: i18n("White Screen"); keyAction: "show.white"; icon.name: "video-display"; on: root.show.blank.a > 0 && root.show.blank.r > 0; onTriggered: root.presenter.blank("white") }
    Office.CheckEntry { text: i18n("Pause"); keyAction: "show.pause"; icon.name: "media-playback-pause"; on: root.show.paused; onTriggered: root.show.paused = !root.show.paused }
    MenuSeparator {}
    Office.CheckEntry { text: i18n("Presenter Console"); icon.name: "view-presentation"; on: root.presenter.hasConsole; onTriggered: root.presenter.toggleConsole() }
    Office.MenuEntry { text: i18n("Swap Displays"); keyAction: "show.swap"; icon.name: "view-refresh"; enabled: root.presenter.hasConsole; onTriggered: root.presenter.swapped = !root.presenter.swapped }
    Office.CheckEntry { text: i18n("Full Screen"); keyAction: "show.fullScreen"; icon.name: "view-fullscreen"; on: !root.presenter.windowed; onTriggered: root.presenter.windowed = !root.presenter.windowed }
    MenuSeparator {}
    Office.MenuEntry { text: i18n("End Slide Show"); keyAction: "show.end"; icon.name: "window-close"; onTriggered: root.show.end() }
}
