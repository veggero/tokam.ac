// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import org.kde.kirigami as Kirigami
import Office as Office

// A colour of a panel: a field of it, which opens the colours. As the number LibreOffice has for it.
ComboBox {
    id: box

    property int color: 0
    property string name: i18n("Color")
    // Several that differ.
    property bool mixed: false
    // `theme` is the theme's own word for it, or null.
    signal picked(int color, var theme)

    readonly property string code: "#" + box.color.toString(16).padStart(6, "0")
    implicitWidth: Office.SettingStyle.fieldHeight * 2
    wheelEnabled: false
    Accessible.name: box.name
    ToolTip.text: box.name
    ToolTip.visible: box.hovered && !box.popup?.visible
    ToolTip.delay: Kirigami.Units.toolTipDelay

    // Made when it is about to be needed: a panel has many.
    readonly property bool wanted: box.pressed || box.activeFocus
    onWantedChanged: if (box.wanted && !(box.popup instanceof Office.ColorPalette)) box.popup = colors.createObject(box)
    Component {
        id: colors
        Office.ColorPalette {
            y: box.height
            margins: Kirigami.Units.smallSpacing
            current: box.code
            onPicked: (color, theme) => box.picked(parseInt(color.slice(1), 16), theme)
        }
    }

    contentItem: Item {
        // As wide as hides the arrow of the box: its tip showed at the right.
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            anchors.horizontalCenter: parent.horizontalCenter
            width: parent.width + 4
            height: Math.round(Kirigami.Units.gridUnit * 0.9)
            radius: 3
            visible: !box.mixed
            color: box.code
            border.color: Qt.alpha(Kirigami.Theme.textColor, 0.2)
        }
        Office.MutedLabel {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width
            visible: box.mixed
            text: i18nc("@info several values that differ", "Mixed")
            elide: Text.ElideRight
        }
    }
}
