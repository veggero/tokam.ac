// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import org.kde.kirigami as Kirigami
import Office as Office

// What moves on the slide, in order, and under it everything about the effects picked.
Item {
    id: root

    readonly property var animations: Office.Editing.editor?.kindEditor?.animations ?? null
    readonly property bool some: (root.animations?.effects.length ?? 0) > 0
    readonly property bool picked: !!root.animations?.first
    implicitWidth: Kirigami.Units.gridUnit * 15

    function playFrom() { root.animations.play(root.animations.effects.slice(root.animations.first.id)) }

    Office.PanelHeader {
        id: header
        width: parent.width
        title: i18nc("@title:group what moves on a slide", "Animations")
        Office.MiniButton {
            id: add
            visible: root.picked || (root.animations?.targets ?? 0) > 0
            icon.name: "list-add"
            tip: i18n("Add an effect")
            down: pressed || chooser.shown
            ToolTip.visible: hovered && !chooser.shown
            onClicked: chooser.shown ? chooser.item.close() : chooser.openOn(add, true)
        }
        Office.MiniButton {
            visible: root.picked
            icon.name: "edit-delete-remove"
            tip: i18ncp("@info:tooltip", "Remove the effect", "Remove the effects", root.animations?.picked.length ?? 1)
            onClicked: root.animations.remove()
        }
        Office.MiniButton {
            visible: root.some
            icon.name: "media-playback-start"
            tip: root.picked ? i18n("Play from the picked effect on") : i18n("Play everything")
            onClicked: root.picked ? root.playFrom() : root.animations.play(null)
        }
    }

    SplitView {
        anchors.top: header.bottom
        anchors.bottom: parent.bottom
        width: parent.width
        orientation: Qt.Vertical
        visible: root.some
        handle: Kirigami.Separator {
            id: line
            containmentMask: Item { y: -4; height: 9; width: line.width }
        }

        Office.EffectList {
            id: list
            animations: root.animations
            SplitView.fillHeight: true
            SplitView.minimumHeight: Kirigami.Units.gridUnit * 6
            onMenuRequested: menu.load().popup()
        }
        Office.SidePanel {
            visible: root.picked
            SplitView.preferredHeight: Math.round(root.height * 0.55)
            SplitView.minimumHeight: Kirigami.Units.gridUnit * 6
            Office.EffectSettings { animations: root.animations }
        }
    }

    // Until something moves.
    Kirigami.PlaceholderMessage {
        anchors.centerIn: parent
        width: parent.width - Kirigami.Units.gridUnit * 2
        visible: !!root.animations?.ready && !root.some
        icon.name: "media-playback-start"
        text: i18n("No animations")
        explanation: add.visible ? i18n("The effects of this slide show here in their order.") : i18n("Select an object to animate it.")
    }

    Office.MenuLoader {
        id: chooser
        function openOn(item, more) {
            chooser.load()
            chooser.item.more = more
            chooser.item.parent = item
            chooser.item.y = item.height
            chooser.item.open()
        }
        sourceComponent: Office.EffectChooser {
            animations: root.animations
            columns: 4
            margins: Kirigami.Units.smallSpacing
        }
    }
    Office.MenuLoader {
        id: menu
        sourceComponent: Office.EffectMenu {
            animations: root.animations
            onChangeAsked: chooser.openOn(add, false)
            onPlayFromAsked: root.playFrom()
        }
    }
}
