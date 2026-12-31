// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import Office as Office

// What a colour is made with: the square and its bars, the colour as a number, the ones used before.
ColumnLayout {
    id: root

    required property Office.ColorPicker picker
    // What the "before" half of the preview shows.
    property color initialColor: "#ffffff"
    // Return in the field of the colour's number.
    signal accepted()

    spacing: Kirigami.Units.largeSpacing

    // Upright bars of the picker: a gradient, the marker riding it, and the drag that sets it,
    // `position` running 0 at the top to 1 at the bottom.
    component ColorBar: Item {
        id: bar
        required property Gradient fill
        required property real position
        signal dragged(real fraction)
        Layout.preferredWidth: Kirigami.Units.gridUnit
        Layout.preferredHeight: Kirigami.Units.gridUnit * 8

        Rectangle {
            anchors.fill: parent
            radius: Kirigami.Units.cornerRadius
            border.width: 1
            border.color: Qt.rgba(0, 0, 0, 0.25)
            gradient: bar.fill
        }
        // A window on the bar, kept inside it at both ends.
        Item {
            width: parent.width
            height: 11
            y: Math.max(0, Math.min(parent.height - height, bar.position * parent.height - height / 2))
            Rectangle { anchors.fill: parent; radius: 3; color: "transparent"; border.width: 1; border.color: Qt.rgba(0, 0, 0, 0.7) }
            Rectangle { anchors.fill: parent; anchors.margins: 1; radius: 2; color: "transparent"; border.width: 2; border.color: "#ffffff" }
        }
        MouseArea {
            anchors.fill: parent
            preventStealing: true
            function at(y) { bar.dragged(Math.max(0, Math.min(1, y / Math.max(1, height)))) }
            onPressed: (mouse) => at(mouse.y)
            onPositionChanged: (mouse) => { if (pressed) at(mouse.y) }
        }
    }

    component SquareLayer: Rectangle {
        anchors.fill: parent
        radius: Kirigami.Units.cornerRadius
    }

    function hslColor(h, s, l) { return Qt.hsla(h / 360, s, l, 1) }

    // The saturation/value square and the hue, saturation, lightness and alpha bars beside it.
    RowLayout {
        Layout.fillWidth: true
        spacing: Kirigami.Units.smallSpacing

        // Saturation across, value down, over the hue the bar beside it is showing.
        Item {
            id: square
            Layout.fillWidth: true
            Layout.preferredHeight: Kirigami.Units.gridUnit * 8
            Layout.rightMargin: Kirigami.Units.largeSpacing - Kirigami.Units.smallSpacing

            SquareLayer { color: Qt.hsva(root.picker.hue / 360, 1, 1, 1) }
            SquareLayer {
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: "#ffffffff" }
                    GradientStop { position: 1.0; color: "#00ffffff" }
                }
            }
            SquareLayer {
                gradient: Gradient {
                    GradientStop { position: 0.0; color: "#00000000" }
                    GradientStop { position: 1.0; color: "#ff000000" }
                }
            }
            SquareLayer { color: "transparent"; border.width: 1; border.color: Qt.rgba(0, 0, 0, 0.25) }

            // Two rings, light over dark, visible against every corner.
            Item {
                width: Kirigami.Units.iconSizes.small
                height: width
                x: root.picker.saturation * square.width - width / 2
                y: (1 - root.picker.value) * square.height - height / 2
                Rectangle { anchors.fill: parent; radius: width / 2; color: "transparent"; border.width: 2; border.color: "#ffffff" }
                Rectangle { anchors.fill: parent; anchors.margins: 2; radius: width / 2; color: "transparent"; border.width: 1; border.color: Qt.rgba(0, 0, 0, 0.6) }
            }

            MouseArea {
                anchors.fill: parent
                preventStealing: true
                cursorShape: Qt.CrossCursor
                function pick(mx, my) { root.picker.setSaturationValue(mx / Math.max(1, width), 1 - my / Math.max(1, height)) }
                onPressed: (mouse) => pick(mouse.x, mouse.y)
                onPositionChanged: (mouse) => { if (pressed) pick(mouse.x, mouse.y) }
            }
        }

        ColorBar {
            position: root.picker.hue / 360
            onDragged: (f) => root.picker.hue = f * 360
            fill: Gradient {
                GradientStop { position: 0.000; color: "#ff0000" }
                GradientStop { position: 0.167; color: "#ffff00" }
                GradientStop { position: 0.333; color: "#00ff00" }
                GradientStop { position: 0.500; color: "#00ffff" }
                GradientStop { position: 0.667; color: "#0000ff" }
                GradientStop { position: 0.833; color: "#ff00ff" }
                GradientStop { position: 1.000; color: "#ff0000" }
            }
        }
        ColorBar {
            position: 1 - root.picker.hsl.s
            onDragged: (f) => root.picker.setHslChannel(1, 1 - f)
            fill: Gradient {
                GradientStop { position: 0.0; color: root.hslColor(root.picker.hsl.h, 1, root.picker.hsl.l) }
                GradientStop { position: 1.0; color: root.hslColor(root.picker.hsl.h, 0, root.picker.hsl.l) }
            }
        }
        ColorBar {
            position: 1 - root.picker.hsl.l
            onDragged: (f) => root.picker.setHslChannel(2, 1 - f)
            fill: Gradient {
                GradientStop { position: 0.0; color: "#ffffff" }
                GradientStop { position: 0.5; color: root.hslColor(root.picker.hsl.h, root.picker.hsl.s, 0.5) }
                GradientStop { position: 1.0; color: "#000000" }
            }
        }
        ColorBar {
            visible: root.picker.showAlpha
            position: 1 - root.picker.alpha
            onDragged: (f) => root.picker.alpha = 1 - f
            fill: Gradient {
                GradientStop { position: 0.0; color: Qt.alpha(root.picker.color, 1) }
                GradientStop { position: 1.0; color: Qt.alpha(root.picker.color, 0) }
            }
            Office.AlphaChecker { anchors.fill: parent; cell: 5; z: -1 }
        }
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: Kirigami.Units.largeSpacing

        // The colour you had against the colour you are making, edge to edge. The swatch
        // gives up its room before the hex value does.
        Item {
            Layout.fillWidth: true
            Layout.minimumWidth: Kirigami.Units.gridUnit * 2
            Layout.preferredWidth: Kirigami.Units.gridUnit * 4
            Layout.maximumWidth: Kirigami.Units.gridUnit * 4
            Layout.preferredHeight: hexField.implicitHeight

            Office.AlphaChecker { anchors.fill: parent; cell: 5 }
            Row {
                anchors.fill: parent
                Rectangle {
                    width: parent.width / 2
                    height: parent.height
                    color: root.initialColor
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.picker.setFromColor(root.initialColor)
                    }
                    HoverHandler { id: revertHover }
                    ToolTip.visible: revertHover.hovered
                    ToolTip.delay: Kirigami.Units.toolTipDelay
                    ToolTip.text: i18n("Original color. Click to restore it.")
                }
                Rectangle {
                    width: parent.width / 2
                    height: parent.height
                    color: root.picker.color
                }
            }
            // The seam, so two nearly equal halves still read as two.
            Rectangle { x: Math.round(parent.width / 2); width: 1; height: parent.height; color: Qt.rgba(0, 0, 0, 0.35) }
            Rectangle { anchors.fill: parent; color: "transparent"; border.width: 1; border.color: Qt.rgba(0, 0, 0, 0.25) }
        }
        FontMetrics {
            id: hexMetrics
            font: hexField.font
        }

        // Restoring the binding puts the canonical spelling back: "f00" reads as "#ff0000".
        TextField {
            id: hexField
            objectName: "hexField"
            Layout.fillWidth: true
            // Room for the longest value it takes, alpha included.
            Layout.minimumWidth: Math.ceil(hexMetrics.advanceWidth("#DDDDDDDD")) + leftPadding + rightPadding
            horizontalAlignment: TextInput.AlignHCenter
            text: root.picker.hexText
            maximumLength: 9
            inputMethodHints: Qt.ImhNoAutoUppercase | Qt.ImhNoPredictiveText
            function commit() {
                root.picker.applyHex(text)
                text = Qt.binding(() => root.picker.hexText)
            }
            onEditingFinished: commit()
            // Return takes the colour typed, as a colour dialog's OK: left
            // open, the Escape that then closed it took the colour back.
            Keys.onReturnPressed: { commit(); root.accepted() }
            Keys.onEnterPressed: { commit(); root.accepted() }
        }

        Row {
            Repeater {
                model: [i18n("RGB"), i18n("HSL")]
                Button {
                    required property int index
                    required property string modelData
                    text: modelData
                    checkable: true
                    checked: root.picker.entryMode === index
                    onClicked: root.picker.entryMode = index
                }
            }
        }
    }

    // The four numeric boxes, in whichever entry mode is on.
    RowLayout {
        Layout.fillWidth: true
        spacing: Kirigami.Units.largeSpacing
        Repeater {
            model: 4
            RowLayout {
                id: channel
                required property int index
                visible: channel.index < 3 || root.picker.showAlpha
                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing

                // The picker's accessors are plain calls, so the colour and mode are read here to re-run on.
                readonly property var reading: {
                    if (root.picker.color.a < 0 || root.picker.entryMode < 0) return ({})
                    return { name: root.picker.channelName(channel.index), max: root.picker.channelMax(channel.index), value: root.picker.channelValue(channel.index) }
                }

                Label {
                    objectName: "channelLabel" + channel.index
                    text: channel.reading.name
                    font: Kirigami.Theme.smallFont
                    color: Kirigami.Theme.disabledTextColor
                }
                Office.DraggableValueBox {
                    objectName: "channelBox" + channel.index
                    Accessible.name: channel.reading.name
                    Layout.fillWidth: true
                    from: 0
                    to: channel.reading.max
                    value: channel.reading.value
                    onValueEdited: (v) => root.picker.setChannel(channel.index, Math.round(v))
                }
            }
        }
    }

    Kirigami.Separator { Layout.fillWidth: true }

    Label {
        text: i18n("Recently used")
        font: Kirigami.Theme.smallFont
        color: Kirigami.Theme.disabledTextColor
    }

    // The colours picked so far, always the full dozen slots so swatches never move.
    RowLayout {
        Layout.fillWidth: true
        Layout.preferredHeight: Kirigami.Units.gridUnit * 1.2
        spacing: Kirigami.Units.smallSpacing
        Repeater {
            model: Office.RecentColors.limit
            Item {
                id: slot
                required property int index
                readonly property string swatchColor: Office.RecentColors.colors[slot.index] || ""
                readonly property bool filled: swatchColor !== ""
                Layout.fillWidth: true
                Layout.fillHeight: true

                Office.AlphaChecker { anchors.fill: parent; visible: slot.filled; cell: 4 }
                Rectangle {
                    anchors.fill: parent
                    radius: Kirigami.Units.cornerRadius
                    color: slot.filled ? slot.swatchColor : "transparent"
                    border.width: 1
                    border.color: slot.filled ? Qt.rgba(0, 0, 0, 0.25) : Kirigami.Theme.disabledTextColor
                    opacity: slot.filled ? 1 : 0.35
                }
                MouseArea {
                    anchors.fill: parent
                    enabled: slot.filled
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.picker.setFromColor(slot.swatchColor)
                }
                HoverHandler { id: slotHover }
                ToolTip.visible: slot.filled && slotHover.hovered
                ToolTip.delay: Kirigami.Units.toolTipDelay
                ToolTip.text: slot.swatchColor
            }
        }
    }
}
