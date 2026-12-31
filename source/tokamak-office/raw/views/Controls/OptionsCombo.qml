// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

// A list of options, showing the one stored: choosing one asks for it, and what is shown follows what is stored.
ComboBox {
    id: combo
    objectName: "optionsCombo"

    required property var options
    // What each option reads as; the options themselves by default.
    property var displayOptions: combo.options
    required property int storedIndex
    // Shown instead of the option, where what it is for has several.
    property string detail
    signal refresh()

    Layout.fillWidth: true
    model: combo.displayOptions
    displayText: combo.displayOptions[combo.storedIndex] || combo.detail
    currentIndex: combo.storedIndex
    // A wheel over it scrolls the panel rather than change the choice.
    wheelEnabled: false

    // The list is as wide as its longest option, not the box, up to the window's.
    Binding {
        target: combo.popup
        property: "width"
        value: Math.max(combo.width, Math.min(Math.ceil(combo.popup.implicitWidth), (combo.Window.window?.width ?? Infinity) - Kirigami.Units.smallSpacing * 2))
    }

    // A name the box cuts is read whole on hovering it.
    TextMetrics {
        id: metrics
        font: combo.font
        text: combo.displayText
    }
    ToolTip.text: combo.displayText
    ToolTip.visible: combo.hovered && metrics.advanceWidth > combo.availableWidth && !combo.popup.visible
    ToolTip.delay: Kirigami.Units.toolTipDelay

    Connections {
        target: combo.popup
        function onAboutToShow() {
            combo.refresh()
            combo.currentIndex = Qt.binding(() => combo.storedIndex)
        }
    }
}
