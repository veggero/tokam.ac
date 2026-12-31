// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import org.kde.kirigami as Kirigami
import Office as Office

// A window of a slide show, over a whole screen or not: the slides, or the presenter's view of them. Which of the
// two may change while it is there, for the displays to be swapped.
ApplicationWindow {
    id: window

    required property Item presenter
    property string role: "show"
    property bool full: true
    readonly property bool shows: window.role === "show"

    // Of its own, not a dialog of the window it was started from.
    transientParent: null
    flags: Qt.Window | (window.shows && window.presenter.settings.onTop ? Qt.WindowStaysOnTopHint : 0)
    title: window.shows ? i18nc("@title:window %1 a presentation", "%1 — Slide Show", window.presenter.document?.name ?? "")
                        : i18nc("@title:window %1 a presentation", "%1 — Presenter Console", window.presenter.document?.name ?? "")
    minimumWidth: Kirigami.Units.gridUnit * 20
    minimumHeight: Kirigami.Units.gridUnit * 14
    color: window.shows ? "black" : Kirigami.Theme.backgroundColor

    onClosing: (close) => {
        // The windows go when the show is over, all together.
        close.accepted = false
        if (window.shows) window.presenter.stop()
        else window.presenter.toggleConsole()
    }
    function appear() { window.visibility = window.full ? Window.FullScreen : Window.Windowed }
    onFullChanged: if (window.visible) window.appear()
    Component.onCompleted: {
        // Not kept so: a screen or a hand gives it another size.
        window.width = Math.round(Math.min(window.screen.width * 0.8, Kirigami.Units.gridUnit * 60))
        window.height = Math.round(window.width / (window.shows ? window.presenter.deck.aspect : 16 / 10))
        // Its screen is the one it is at as it is first seen.
        window.x = window.screen.virtualX + Math.round((window.screen.width - window.width) / 2)
        window.y = window.screen.virtualY + Math.round((window.screen.height - window.height) / 2)
        window.appear()
        if (window.shows) window.requestActivate()
    }

    Loader {
        anchors.fill: parent
        focus: true
        sourceComponent: window.shows ? slides : consoleView
        onLoaded: item.forceActiveFocus()
    }
    Component {
        id: slides
        FocusScope {
            // Dark beside the slide, whatever the colors of the desktop are.
            Rectangle { anchors.fill: parent; color: "black" }
            Office.ShowSurface { anchors.fill: parent; focus: true; presenter: window.presenter; leads: true }
        }
    }
    Component {
        id: consoleView
        Office.PresenterConsole { presenter: window.presenter }
    }
}
