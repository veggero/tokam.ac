// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import Office as Office

// The colour picker popup around a Office.ColorPicker. Edits are live, and
// Escape takes them back. A Popover, so Save and Undo still work while it is open.
Office.Popover {
    id: root

    // The colour the popup opened on, which the "before" half of the preview keeps showing.
    property color initialColor: "#ffffff"
    property bool showAlpha: true
    property bool cancelling: false
    // Built at the first open: every colour row owns one of these.
    property bool built: false

    signal picked(color newColor)

    Office.ColorPicker {
        id: colors
        showAlpha: root.showAlpha
        onPicked: (c) => root.picked(c)
    }

    function cancel() {
        root.cancelling = true
        root.close()
    }

    // Open on `c`, or move an open popup to it.
    function openOn(c) {
        root.initialColor = c
        if (root.visible) colors.reset(c)
        else root.open()
    }

    onAboutToShow: {
        root.built = true
        root.cancelling = false
        colors.reset(root.initialColor)
    }

    // As it starts to hide, not once it has faded out: the press outside that closed it goes on to what it was on.
    onAboutToHide: {
        if (root.cancelling) root.picked(root.initialColor)
        else Office.RecentColors.remember(colors.hexText)
        root.cancelling = false
    }

    // As wide as its rows need, the fourth (alpha) bar and the channel boxes
    // included: its margins keep it inside the window, but content wider than
    // the popup spills past both.
    width: Math.max(340, implicitContentWidth + leftPadding + rightPadding)
    padding: Kirigami.Units.largeSpacing
    margins: Kirigami.Units.smallSpacing

    Loader {
        anchors.fill: parent
        focus: true
        active: root.built
        sourceComponent: bodyComponent
        Keys.onEscapePressed: (event) => { root.cancelling = true; event.accepted = false }
    }

    Component {
        id: bodyComponent
        Office.ColorPickerArea {
            picker: colors
            initialColor: root.initialColor
            onAccepted: root.close()
        }
    }
}
