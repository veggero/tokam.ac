// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import Office as Office

// The colours to pick from under a button: the document's theme, the usual ones,
// those used lately, and any other in the picker.
Office.Popover {
    id: root

    property Office.OfficeDocument document: Office.Editing.document
    // "Automatic", "None"…: what no colour is called.
    property string noneText
    property string current
    // `color` as "#rrggbb", or "" for none; `theme` is the theme's own word for it, or null.
    signal picked(string color, var theme)

    readonly property var usual: [
        ["#000000", "#434343", "#666666", "#999999", "#b7b7b7", "#cccccc", "#d9d9d9", "#eeeeee", "#f6f6f6", "#ffffff"],
        ["#b3261e", "#e5484d", "#f2994a", "#f2c94c", "#7bb661", "#2e8b57", "#26a69a", "#3daee9", "#2a6fb8", "#7a4fb5"]
    ]

    padding: Kirigami.Units.largeSpacing

    function take(color, theme) {
        if (color !== "") Office.RecentColors.remember(color)
        root.picked(color, theme ?? null)
        root.close()
    }

    component Swatch: Rectangle {
        id: swatch
        property string tint
        property string name
        property var theme: null
        implicitWidth: Math.round(Kirigami.Units.gridUnit * 1.1)
        implicitHeight: implicitWidth
        radius: 3
        color: swatch.tint
        border.width: 1
        border.color: Qt.alpha(Kirigami.Theme.textColor, 0.2)
        activeFocusOnTab: true
        Accessible.role: Accessible.Button
        Accessible.name: swatch.name || swatch.tint
        Keys.onReturnPressed: root.take(swatch.tint, swatch.theme)
        Keys.onSpacePressed: root.take(swatch.tint, swatch.theme)
        Rectangle {
            anchors.fill: parent
            anchors.margins: -2
            radius: 5
            color: "transparent"
            border.width: 2
            border.color: Kirigami.Theme.highlightColor
            visible: hover.hovered || swatch.activeFocus || swatch.tint === root.current
        }
        HoverHandler { id: hover }
        TapHandler { onTapped: root.take(swatch.tint, swatch.theme) }
        ToolTip.text: swatch.name || swatch.tint
        ToolTip.visible: hover.hovered
        ToolTip.delay: Kirigami.Units.toolTipDelay
    }
    component Heading: Kirigami.ListSectionHeader { Layout.fillWidth: true; leftPadding: 0 }

    ColumnLayout {
        spacing: Kirigami.Units.smallSpacing * 1.5

        ToolButton {
            visible: root.noneText !== ""
            text: root.noneText
            icon.name: "edit-none"
            Layout.fillWidth: true
            onClicked: root.take("")
        }
        Heading { text: i18n("Theme colors"); visible: themed.count > 0 }
        ColumnLayout {
            spacing: 3
            visible: themed.count > 0
            Repeater {
                id: themed
                model: root.document?.palettes.ThemeColors ?? []
                RowLayout {
                    id: line
                    required property var modelData
                    required property int index
                    spacing: 3
                    Layout.bottomMargin: index === 0 ? 3 : 0
                    Repeater {
                        model: line.modelData
                        Swatch {
                            required property var modelData
                            tint: "#" + modelData.Value
                            name: modelData.Name
                            theme: modelData.Data
                        }
                    }
                }
            }
        }
        Heading { text: i18n("Colors") }
        ColumnLayout {
            spacing: 3
            Repeater {
                model: root.usual
                RowLayout {
                    id: usualLine
                    required property var modelData
                    spacing: 3
                    Repeater {
                        model: usualLine.modelData
                        Swatch { required property string modelData; tint: modelData }
                    }
                }
            }
        }
        Heading { text: i18n("Recent"); visible: recent.count > 0 }
        Flow {
            spacing: 3
            Layout.fillWidth: true
            Layout.preferredWidth: 0
            visible: recent.count > 0
            Repeater {
                id: recent
                model: Office.RecentColors.colors.slice(0, 10)
                Swatch { required property string modelData; tint: modelData }
            }
        }
        ToolButton {
            text: i18nc("@action:button", "Other Color…")
            icon.name: "color-picker"
            Layout.fillWidth: true
            onClicked: { other.initialColor = root.current || "#3daee9"; other.open() }
            Office.ColorPickerPopup {
                id: other
                property string last
                showAlpha: false
                onPicked: (color) => other.last = String(color)
                onOpened: other.last = ""
                onClosed: if (other.last !== "") root.take(other.last)
            }
        }
    }
}
