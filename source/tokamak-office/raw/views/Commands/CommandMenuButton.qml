// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import org.kde.kirigami as Kirigami
import Office as Office

// A command button that opens something under it: a menu, or a popover of
// choices. With `split`, the button does its command and an arrow beside it opens.
Row {
    id: root

    property alias command: button.command
    property alias arguments: button.arguments
    property alias label: button.label
    property alias labelled: button.labelled
    property alias tip: button.tip
    property alias run: button.run
    property alias iconName: button.icon.name
    property alias status: button.status
    readonly property alias button: button
    property bool split: false
    // Whether the arrow opens: what is under it may do where the button's own command cannot.
    property bool choosable: button.status.enabled
    // A Menu or a Popup, made the first time it opens.
    property Component popup
    readonly property alias opened: loader.shown

    function toggle() {
        const popup = loader.load()
        if (popup.visible) return popup.close()
        popup.y = Qt.binding(() => root.height)
        // Popups stay in the window; a menu near its right edge opens towards the left.
        popup.open()
    }
    function close() { if (loader.item) loader.item.close() }

    Office.CommandButton {
        id: button
        tip: root.split && Office.CommandCatalog.ready ? Office.CommandCatalog.tip(button.command, button.kind) : ""
        height: root.height || implicitHeight
        enabled: root.split ? status.enabled : true
        on: status.checked && root.split
        down: pressed || (!root.split && loader.shown)
        ToolTip.visible: hovered && telling && !loader.shown
        run: () => root.split ? status.trigger(button.arguments) : root.toggle()
        // The style draws the arrow of a button with a menu.
        Accessible.role: root.split ? Accessible.Button : Accessible.ButtonMenu
    }
    ToolButton {
        id: arrowButton
        visible: root.split
        height: button.height
        width: Kirigami.Units.iconSizes.small + Kirigami.Units.smallSpacing
        padding: 0
        focusPolicy: Qt.TabFocus
        down: pressed || loader.shown
        icon.name: "arrow-down"
        icon.width: Math.round(Kirigami.Units.iconSizes.small * 0.75)
        icon.height: Math.round(Kirigami.Units.iconSizes.small * 0.75)
        display: AbstractButton.IconOnly
        text: i18nc("@action:button opens the choices of the button before it", "Choices for %1", button.label)
        enabled: root.choosable
        onClicked: root.toggle()
    }

    Office.MenuLoader {
        id: loader
        sourceComponent: root.popup
        onLoaded: {
            loader.item.parent = root
            loader.item.closePolicy = Popup.CloseOnEscape | Popup.CloseOnPressOutsideParent
        }
    }
}
