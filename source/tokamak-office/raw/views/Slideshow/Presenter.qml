// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtCore
import QtQuick
import QtQuick.Controls
import org.kde.kirigami as Kirigami
import Office as Office

// The slide show of a presentation: its windows, what the keys do in them, and what is asked once it is over.
//   presenter.start()                    as the presentation says, from its first slide
//   presenter.start({ slide: 3 })        also: custom (a custom show's name), windowed, rehearse
Item {
    id: root

    readonly property Office.OfficeDocument document: Office.Editing.document
    readonly property bool running: root.places.length > 0
    readonly property alias deck: deck
    readonly property alias show: show
    readonly property alias tools: tools
    // How the presentation is to be shown, and its custom shows, for the commands about them.
    readonly property var settings: about.value?.settings ?? {}
    readonly property var customShows: about.value?.shows ?? []

    // --- Its windows ---

    // [{ screen, role: "show" or "console", full }]
    property var places: []
    property bool windowed: false
    property bool swapped: false
    readonly property bool hasConsole: root.places.some(p => p.role === "console")
    // The slides on it: a list of all of them, over the show or in the presenter's window.
    property bool listing: false
    // What was typed of a slide's number.
    property string typed: ""
    onTypedChanged: if (root.typed) forgetTyped.restart()
    Timer { id: forgetTyped; interval: 4000; onTriggered: root.typed = "" }

    property alias consoleMode: kept.consoleMode
    Settings {
        id: kept
        category: "SlideShow"
        // The presenter's window: "auto" where there is another screen, "window", or "off".
        property string consoleMode: "auto"
        property real notesSize: 1.4
        property color penColor: "#e01b24"
        property real penWidth: 0.004
    }
    readonly property alias kept: kept

    function start(options) {
        if (root.running || !root.document) return
        root.options = options ?? {}
        root.windowed = root.options.windowed ?? root.settings.fullScreen === false
        root.swapped = false
        root.listing = false
        root.typed = ""
        tools.reset()
        if (root.settings.pen) tools.tool = "pen"
        root.arrange()
        deck.load()
    }
    property var options: ({})
    function stop() { show.end() }

    function arrange() {
        const screens = Array.from(Qt.application.screens)
        const mine = screens.find(s => s.name === root.Screen.name) ?? screens[0]
        const others = screens.filter(s => s !== mine)
        // The settings' "Display": 0 is another one than this, -1 all of them.
        const display = root.settings.display ?? 0
        const chosen = screens[display - 1] ?? others[0] ?? mine
        const shows = root.windowed ? [mine] : display === -1 ? screens : [chosen]
        const made = shows.map(s => ({ screen: s, role: "show" }))
        const free = shows.includes(mine) ? screens.find(s => !shows.includes(s)) : mine
        if (root.consoleMode === "window" || (root.consoleMode === "auto" && free && !root.windowed))
            made.push({ screen: free ?? mine, role: "console", full: root.consoleMode === "auto" })
        const told = places => places.map(p => p.screen.name + p.role).join()
        if (told(made) !== told(root.places)) root.places = made
    }
    Connections {
        target: Qt.application
        enabled: root.running
        // One was unplugged, or came: the show goes on where it now fits.
        function onScreensChanged() { Qt.callLater(root.arrange) }
    }
    function toggleConsole() {
        const there = root.places.filter(p => p.role !== "console")
        const mine = there[0].screen
        const free = Array.from(Qt.application.screens).find(s => !there.some(p => p.screen === s))
        root.places = root.hasConsole ? there : [...there, { screen: free ?? mine, role: "console", full: !!free && !root.windowed }]
        root.swapped = false
    }

    Instantiator {
        model: root.places
        Office.ShowWindow {
            required property var modelData
            presenter: root
            screen: modelData.screen
            role: root.swapped && root.hasConsole ? (modelData.role === "show" ? "console" : "show") : modelData.role
            full: shows ? !root.windowed : modelData.full ?? !root.windowed
        }
    }

    // --- The show ---

    Office.ShowDeck {
        id: deck
        document: root.running ? root.document : null
        onChanged: if (ready && root.running && show.state === Office.SlideShow.Off) root.begin()
    }
    function begin() {
        show.rehearsing = !!root.options.rehearse
        show.start(root.options.slide ?? -1, root.options.custom ?? "")
    }
    Office.SlideShow {
        id: show
        deck: deck
        onFinished: root.over()
        onRehearsed: (times) => root.times = times
        onOpenRequested: (address) => Qt.openUrlExternally(address)
        onSoundRequested: (file, loops) => {
            if (file) sounds.active = true
            sounds.item?.sound(file, loops)
        }
        onSlideChanged: tools.lift()
    }
    Office.ShowTools {
        id: tools
        color: kept.penColor
        width: kept.penWidth
        slide: show.state === Office.SlideShow.Showing ? show.index : -1
        aspect: deck.aspect
    }
    Loader { id: sounds; active: false; source: Qt.resolvedUrl("ShowSound.qml") }
    Office.KeepAwake { active: root.running; reason: i18n("A slide show is on") }

    // --- After it ---

    property var times: null
    function over() {
        const last = show.index
        const drawings = tools.drawings()
        sounds.active = false
        root.places = []
        root.listing = false
        if (last >= 0) root.document.part = last
        Office.Editing.editor?.focusDocument()
        if (drawings.length) keepDrawings.load().ask(drawings)
        if (root.times) keepTimes.load().ask(root.times)
        root.times = null
    }
    Office.DialogLoader {
        id: keepTimes
        host: root
        sourceComponent: Office.QuestionDialog {
            id: timesDialog
            property var times: ({})
            readonly property real total: Object.values(timesDialog.times).reduce((sum, t) => sum + t, 0)
            function ask(times) { timesDialog.times = times; timesDialog.open() }
            parent: Overlay.overlay
            title: i18nc("@title:window", "Keep the Timings?")
            subtitle: i18np("The slide show took %2. Each slide can go on to the next by itself after the time it was up.", "The %1 slides took %2. Each can go on to the next by itself after the time it was up.",
                Object.keys(timesDialog.times).length, Office.ShowTime.of(timesDialog.total))
            // A click beside it is no answer.
            closePolicy: Popup.CloseOnEscape
            lead: keepTimesAction
            customFooterActions: [
                Kirigami.Action {
                    id: keepTimesAction
                    text: i18n("Keep Timings")
                    icon.name: "chronometer"
                    onTriggered: {
                        timesDialog.close()
                        root.document.call("show.setTimes", { times: timesDialog.times, title: i18n("Rehearse timings") })
                        if (root.settings.manual) root.setSettings({ manual: false })
                    }
                },
                Kirigami.Action { text: i18n("Discard"); icon.name: "edit-delete-remove"; onTriggered: timesDialog.close() }
            ]
        }
    }
    Office.DialogLoader {
        id: keepDrawings
        host: root
        sourceComponent: Office.QuestionDialog {
            id: drawingsDialog
            property var drawings: []
            function ask(drawings) { drawingsDialog.drawings = drawings; drawingsDialog.open() }
            parent: Overlay.overlay
            title: i18nc("@title:window", "Keep the Drawings?")
            subtitle: i18n("What was drawn during the slide show can stay on the slides, as lines to edit.")
            closePolicy: Popup.CloseOnEscape
            lead: keepDrawingsAction
            customFooterActions: [
                Kirigami.Action {
                    id: keepDrawingsAction
                    text: i18n("Keep Drawings")
                    icon.name: "draw-freehand"
                    onTriggered: {
                        drawingsDialog.close()
                        root.document.call("show.keepDrawings", { drawings: drawingsDialog.drawings, title: i18n("Drawings of the slide show") })
                    }
                },
                Kirigami.Action { text: i18n("Discard"); icon.name: "edit-delete-remove"; onTriggered: drawingsDialog.close() }
            ]
        }
    }

    // --- How it is to be ---

    Office.OfficeQuery {
        id: about
        document: root.document
        script: "show.about"
        follows: Office.OfficeQuery.Content
    }
    readonly property var hiddenSlides: about.value?.hidden ?? []
    // [{ name, display }], as the setting has them.
    readonly property var displays: [
        { name: i18nc("@item the screen a slide show is on", "Automatic"), display: 0 },
        // Two of the same make are told apart by where they are plugged in.
        ...Array.from(Qt.application.screens).map((s, i, all) => {
            const name = [s.manufacturer, s.model].filter(t => t).join(" "), same = all.filter(o => [o.manufacturer, o.model].filter(t => t).join(" ") === name).length > 1
            return { name: name === "" ? s.name : same ? i18nc("@item %1 a screen's name, %2 its connector", "%1 (%2)", name, s.name) : name, display: i + 1 }
        }),
        { name: i18nc("@item the screens a slide show is on", "All Screens"), display: -1 }
    ]
    readonly property var consoleModes: [
        { name: i18nc("@item where the presenter console is", "On the Other Screen"), mode: "auto" },
        { name: i18nc("@item where the presenter console is", "In a Window"), mode: "window" },
        { name: i18nc("@item where the presenter console is", "Off"), mode: "off" }
    ]
    function hide(slides, hidden) {
        root.document.call("show.setHidden", { slides: slides, hidden: hidden, title: hidden ? i18n("Hide slide") : i18n("Show slide") }, () => about.refresh())
    }
    function setSettings(values) {
        about.expect({ settings: Object.assign({}, root.settings, values) })
        root.document.call("show.setSettings", { values: values, title: i18n("Slide show settings") }, () => about.refresh())
    }
    function setCustomShow(was, name, slides) {
        root.document.call("show.setCustomShow", { was: was, name: name, slides: slides, title: i18n("Custom show") }, () => about.refresh())
    }

    // What the window does itself of LibreOffice's commands about them.
    readonly property var own: ({
        Presentation: () => root.start(),
        PresentationCurrentSlide: () => root.start({ slide: root.document.part }),
        RehearseTimings: () => root.start({ rehearse: true }),
        PresentationDialog: root.editSettings,
        CustomShowDialog: root.editCustomShows,
        SlideChangeWindow: () => Office.Editing.editor.currentTab = "transitions",
        CustomAnimation: () => Office.Editing.editor.currentTab = "animations"
    })
    function editSettings() { settingsDialog.load().open() }
    function editCustomShows() { showsDialog.load().open() }
    Office.DialogLoader { id: settingsDialog; host: root; sourceComponent: Office.ShowSettingsDialog { presenter: root } }
    Office.DialogLoader { id: showsDialog; host: root; sourceComponent: Office.CustomShowsDialog { presenter: root } }

    // --- Keys ---

    Shortcut { sequences: Office.Keymap.keys("slides.present"); enabled: root.visible; onActivated: root.start() }
    Shortcut { sequences: Office.Keymap.keys("slides.presentHere"); enabled: root.visible; onActivated: root.start({ slide: root.document.part }) }

    // What each key does in the windows of a show; the Keymap has them, a presenter's remote sends some of them.
    readonly property var actions: ({
        "show.next": () => show.next(), "show.previous": () => show.previous(), "show.nextSlide": () => show.nextSlide(), "show.previousSlide": () => show.previousSlide(),
        "show.first": () => show.toFirst(), "show.last": () => show.toLast(), "show.end": () => show.end(),
        "show.list": () => root.listing = !root.listing,
        "show.black": () => root.blank("black"), "show.white": () => root.blank("white"),
        "show.pause": () => show.paused = !show.paused,
        "show.laser": () => tools.pick("laser"), "show.pen": () => tools.pick("pen"), "show.eraser": () => tools.pick("eraser"), "show.pointer": () => tools.pick(""),
        "show.clear": () => tools.clear(),
        "show.swap": () => { if (root.hasConsole) root.swapped = !root.swapped },
        "show.fullScreen": () => root.windowed = !root.windowed,
    })
    // False for a key that does nothing.
    function key(event) {
        const typed = root.typed
        if (event.key === Qt.Key_Escape && (typed || root.listing || tools.tool)) {
            // What was begun is let go of before the show is.
            if (!typed && root.listing) root.listing = false
            else if (!typed) tools.pick("")
        } else if (/^[0-9]$/.test(event.text)) {
            root.typed = (typed + event.text).slice(-4)
            return true
        } else if (typed && event.key === Qt.Key_Backspace) {
            root.typed = typed.slice(0, -1)
            return true
        } else if (typed && (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)) {
            show.goTo(Math.max(0, Math.min(deck.slides.length, Number(typed)) - 1))
        } else {
            const id = Object.keys(root.actions).find(id => Office.Keymap.matches(event, id))
            if (!id) return false
            if (!event.isAutoRepeat || id === "show.next" || id === "show.previous") root.actions[id]()
        }
        root.typed = ""
        return true
    }
    function blank(color) { show.blank = show.blank.a > 0 && Qt.colorEqual(show.blank, color) ? "transparent" : color }
}
