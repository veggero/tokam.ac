// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import org.kde.kirigami as Kirigami
import Office as Office

// A cell as a style makes it, on the sheet's color.
Rectangle {
    id: tile

    // Of calc.styles.
    required property var look
    property string text: tile.look.text
    property bool current: false
    property bool lit: false

    implicitHeight: Office.SettingStyle.fieldHeight
    implicitWidth: label.implicitWidth + Kirigami.Units.smallSpacing * 3
    radius: Kirigami.Units.cornerRadius
    color: tile.look.fill || Kirigami.Theme.backgroundColor
    border.width: tile.current ? 2 : 1
    border.color: tile.current ? Kirigami.Theme.highlightColor : tile.lit ? Kirigami.Theme.hoverColor : Qt.alpha(Kirigami.Theme.textColor, 0.2)

    component Line: Rectangle {
        property string tint
        visible: tint !== ""
        color: tint || "transparent"
        height: 2
        anchors { left: parent.left; right: parent.right; margins: 3 }
    }
    Line { tint: tile.look.top ?? ""; anchors.top: parent.top; anchors.topMargin: 2 }
    Line { tint: tile.look.bottom ?? ""; anchors.bottom: parent.bottom; anchors.bottomMargin: 2 }
    Label {
        id: label
        anchors.fill: parent
        anchors.leftMargin: Kirigami.Units.smallSpacing
        anchors.rightMargin: Kirigami.Units.smallSpacing
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        text: tile.text
        elide: Text.ElideRight
        color: tile.look.color || (Kirigami.ColorUtils.brightnessForColor(tile.color) === Kirigami.ColorUtils.Dark ? "white" : "black")
        font.family: tile.look.font || Kirigami.Theme.defaultFont.family
        font.pointSize: Kirigami.Theme.defaultFont.pointSize
        font.weight: tile.look.bold ? Font.Bold : Font.Normal
        font.italic: tile.look.italic ?? false
        font.underline: tile.look.underlined ?? false
    }
}
