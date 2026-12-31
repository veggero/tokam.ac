// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import Office as Office

// An effect in the list: the click it comes with, how it starts, what it does to what, and when.
ItemDelegate {
    id: row

    required property var effect
    required property var animations
    // In seconds from its click, of the `longest` there is.
    property var times: ({ from: 0, to: 0 })
    property real longest: 1
    // Whether it is the first of its click.
    property bool starts: true
    property bool lifted: false
    // How many go along with it in the hand.
    property int carried: 1
    readonly property color ink: row.highlighted ? Kirigami.Theme.highlightedTextColor : Kirigami.Theme.textColor

    text: row.effect ? row.animations.objectName(row.effect) : ""
    readonly property string what: {
        if (!row.effect) return ""
        const way = row.animations.variantOf(row.effect), name = row.animations.titleOf(row.effect)
        return way ? i18nc("an effect and its direction: Fly In, from left", "%1, %2", name, way.charAt(0).toLowerCase() + way.slice(1)) : name
    }
    readonly property string how: row.effect ? row.animations.startOf(row.effect) : ""
    Accessible.role: Accessible.ListItem
    Accessible.name: [row.text, row.what, row.how].join(", ")

    contentItem: RowLayout {
        spacing: Kirigami.Units.smallSpacing * 1.5

        ColumnLayout {
            spacing: 0
            Layout.preferredWidth: Kirigami.Units.gridUnit
            Layout.maximumWidth: Kirigami.Units.gridUnit
            Label {
                visible: row.starts
                text: row.effect?.click ?? ""
                color: row.ink
                font.weight: Font.DemiBold
                horizontalAlignment: Text.AlignHCenter
                Layout.fillWidth: true
            }
            Kirigami.Icon {
                source: row.effect ? row.animations.triggerOf(row.effect.trigger).icon : ""
                color: row.ink
                opacity: 0.7
                implicitWidth: Kirigami.Units.iconSizes.small
                implicitHeight: implicitWidth
                Layout.alignment: Qt.AlignHCenter
            }
        }
        Office.EffectPicture {
            effect: row.effect?.effect || "libo-motionpath-"
            kind: row.effect?.class ?? ""
            variant: row.effect?.variant ?? ""
            path: row.effect?.path ?? ""
            playing: row.hovered || row.visualFocus
            ink: row.highlighted ? row.ink : "transparent"
            implicitWidth: Math.round(Kirigami.Units.gridUnit * 1.5)
        }
        ColumnLayout {
            spacing: 0
            // Clear of the scroll bar.
            Layout.rightMargin: Kirigami.Units.largeSpacing
            Label {
                text: row.text
                color: row.ink
                elide: Text.ElideRight
                Layout.fillWidth: true
            }
            Label {
                text: row.what
                color: row.ink
                opacity: 0.7
                font: Kirigami.Theme.smallFont
                elide: Text.ElideRight
                Layout.fillWidth: true
            }
            // When, on the time its click takes.
            Item {
                Layout.fillWidth: true
                Layout.topMargin: 3
                implicitHeight: 3
                Rectangle {
                    anchors.fill: parent
                    radius: height / 2
                    color: row.ink
                    opacity: 0.12
                }
                Rectangle {
                    x: parent.width * Math.min(1, row.times.from / row.longest)
                    width: Math.max(3, parent.width * (row.times.to - row.times.from) / row.longest)
                    height: parent.height
                    radius: height / 2
                    color: row.ink
                    opacity: row.highlighted ? 1 : 0.5
                }
            }
        }
    }
    // In the hand it lies over the others.
    Office.FloatingSurface { visible: row.lifted; anchors.fill: parent; z: -2 }
    Kirigami.Badge {
        visible: row.carried > 1
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: -Kirigami.Units.smallSpacing
        text: row.carried
    }
    ToolTip.text: row.effect ? "<b>" + row.text.replace(/&/g, "&amp;").replace(/</g, "&lt;") + "</b><br>" + row.what + "<br>" + row.how.replace(/</g, "&lt;") : ""
    ToolTip.visible: row.hovered && !row.lifted
    ToolTip.delay: Kirigami.Units.toolTipDelay
}
