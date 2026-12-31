// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import org.kde.kirigami as Kirigami
import Office as Office

// What a rule of conditional formatting does to a cell, in small.
Item {
    id: sample

    required property var rule
    // Of calc.styles, for the rules that give one.
    property var styles: []
    property bool lit: false
    implicitWidth: Math.round(Kirigami.Units.gridUnit * 2.6)
    implicitHeight: Office.SettingStyle.fieldHeight

    Loader {
        anchors.fill: parent
        sourceComponent: sample.rule.kind === "scale" ? scale : sample.rule.kind === "bar" ? bar : sample.rule.kind === "icons" ? icons : styled
    }
    Component {
        id: styled
        Office.StyleTile { look: sample.styles.find(style => style.name === sample.rule.style) ?? {}; text: "123" }
    }
    Component {
        id: scale
        Rectangle {
            radius: Kirigami.Units.cornerRadius
            border.width: 1
            border.color: sample.lit ? Kirigami.Theme.hoverColor : Qt.alpha(Kirigami.Theme.textColor, 0.2)
            readonly property var colors: sample.rule.stops.map(stop => stop.color)
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: colors[0] }
                // A stop between two is where the middle of three has its color.
                GradientStop { position: colors.length > 2 ? 0.5 : 0; color: colors[colors.length - 2] }
                GradientStop { position: 1; color: colors[colors.length - 1] }
            }
        }
    }
    Component {
        id: bar
        Rectangle {
            radius: Kirigami.Units.cornerRadius
            color: "white"
            border.width: 1
            border.color: sample.lit ? Kirigami.Theme.hoverColor : Qt.alpha(Kirigami.Theme.textColor, 0.2)
            Rectangle {
                x: 2
                y: 2
                width: Math.round((parent.width - 4) * 0.65)
                height: parent.height - 4
                radius: 2
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: sample.rule.color }
                    GradientStop { position: 1; color: sample.rule.gradient ? "white" : sample.rule.color }
                }
            }
        }
    }
    Component {
        id: icons
        Rectangle {
            radius: Kirigami.Units.cornerRadius
            color: "white"
            border.width: 1
            border.color: sample.lit ? Kirigami.Theme.hoverColor : Qt.alpha(Kirigami.Theme.textColor, 0.2)
            Row {
                anchors.centerIn: parent
                spacing: 1
                scale: Math.min(1, (parent.width - Kirigami.Units.smallSpacing) / width)
                readonly property var set: Office.RuleWords.icons[sample.rule.set].icons
                Repeater {
                    model: sample.rule.reversed ? [...parent.set].reverse() : parent.set
                    Office.RuleIcon { required property var modelData; icon: modelData; small: parent.set.length > 3 }
                }
            }
        }
    }
}
