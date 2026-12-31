// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import org.kde.kirigami as Kirigami
import Office as Office

// A menu entry that a menu can hide when it does not apply to what was
// clicked: hidden, it takes no room, and no focus, so a HidingMenu's arrow
// keys pass over it. It also names the key doing the same, where the style
// shows an Action's shortcut, without binding it: the view's own keys
// (TimelineKeys, WindowKeys) answer it, under their own conditions, and read
// the same Keymap, so a key changed in Settings shows here too.
MenuItem {
    id: item

    height: item.visible ? item.implicitHeight : 0
    activeFocusOnTab: item.visible

    // The Keymap action whose first key is named.
    property string keyAction: ""
    // Which of its keys, for a range of them each doing its own (list.rate's 0 to 5).
    property int keyIndex: 0
    readonly property string keyText: item.keyAction ? Office.Keymap.texts(item.keyAction)[item.keyIndex] ?? "" : ""
    // An Action with a shortcut of its own already has it shown.
    readonly property bool namesKey: item.keyText !== "" && !(item.action && item.action.shortcut)

    readonly property real keySpace: item.namesKey ? keyLabel.implicitWidth + Kirigami.Units.gridUnit : 0
    // Only where there is a key: the style lines up the ones without.
    Binding { target: item; property: item.mirrored ? "leftPadding" : "rightPadding"; value: Office.MenuMeasures.end + item.keySpace; when: item.namesKey }

    Label {
        id: keyLabel
        objectName: "menuItemKey"
        visible: item.namesKey
        text: item.keyText
        x: item.mirrored ? Office.MenuMeasures.end : item.width - width - Office.MenuMeasures.end
        y: item.topPadding + (item.availableHeight - height) / 2
        font: item.font
        color: Kirigami.Theme.disabledTextColor
    }
}
