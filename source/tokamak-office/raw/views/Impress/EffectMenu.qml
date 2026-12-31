// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import Office as Office

// What can be done with the picked effects.
Office.HidingMenu {
    id: menu

    required property var animations
    readonly property int many: menu.animations.picked.length
    signal changeAsked()
    signal playFromAsked()

    Office.MenuEntry { text: i18ncp("@action:inmenu", "Play Effect", "Play Effects", menu.many); icon.name: "media-playback-start"; onTriggered: menu.animations.play(menu.animations.pickedEffects) }
    Office.MenuEntry { text: i18nc("@action:inmenu this effect and the ones after it", "Play from Here"); icon.name: "media-seek-forward"; onTriggered: menu.playFromAsked() }
    MenuSeparator {}
    Office.TriggerMenu { animations: menu.animations }
    Office.MenuEntry { text: i18n("Change Effect…"); icon.name: "edit-entry"; onTriggered: menu.changeAsked() }
    MenuSeparator {}
    Office.MenuEntry { visible: menu.animations.canRise; text: i18n("Move Earlier"); icon.name: "arrow-up"; onTriggered: menu.animations.shift(-1) }
    Office.MenuEntry { visible: menu.animations.canSink; text: i18n("Move Later"); icon.name: "arrow-down"; onTriggered: menu.animations.shift(1) }
    Office.MenuEntry { text: i18nc("@action:inmenu", "Select All"); icon.name: "edit-select-all"; onTriggered: menu.animations.pick(menu.animations.effects.map(effect => effect.id)) }
    MenuSeparator {}
    Office.MenuEntry { text: i18ncp("@action:inmenu", "Remove Effect", "Remove Effects", menu.many); icon.name: "edit-delete-remove"; onTriggered: menu.animations.remove() }
}
