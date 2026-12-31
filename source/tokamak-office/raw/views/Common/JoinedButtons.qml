// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import Office as Office

// A few options side by side, one of them chosen: the style's buttons in the style's field.
Frame {
    id: root

    // [{ text, icon, tip }], either of text and icon optional.
    property var model: []
    // The owner updates its selection in response to activated(); never break its binding.
    property int currentIndex: -1
    // As wide as it is given, every option as wide as the others where their words let it.
    property bool fill: false
    // Options with an icon show only it, their text joining the tooltip, for a header short of room.
    property bool iconsOnly: false
    signal activated(int index)

    padding: Kirigami.Units.smallSpacing / 2
    topPadding: padding
    bottomPadding: padding
    leftPadding: padding
    rightPadding: padding
    Accessible.role: Accessible.Grouping

    contentItem: RowLayout {
        spacing: Kirigami.Units.smallSpacing / 2
        uniformCellSizes: root.fill && implicitWidth <= width
        Repeater {
            model: root.model
            ToolButton {
                id: option
                required property int index
                required property var modelData
                readonly property bool textShown: !!option.modelData.text && !(root.iconsOnly && !!option.modelData.icon)
                Layout.fillWidth: root.fill
                Layout.minimumWidth: 0
                implicitHeight: Office.SettingStyle.fieldHeight - root.padding * 2
                readonly property bool chosen: root.currentIndex === option.index
                // Breeze draws only a checkable one as checked.
                checkable: option.chosen
                checked: option.chosen
                text: option.modelData.text ?? option.modelData.tip ?? ""
                icon.name: option.modelData.icon ?? ""
                icon.width: Kirigami.Units.iconSizes.small
                icon.height: Kirigami.Units.iconSizes.small
                display: !option.textShown ? AbstractButton.IconOnly : option.modelData.icon ? AbstractButton.TextBesideIcon : AbstractButton.TextOnly
                Accessible.role: Accessible.RadioButton
                Accessible.name: option.text
                onClicked: {
                    option.checked = Qt.binding(() => option.chosen)
                    root.activated(option.index)
                }

                ToolTip.text: [option.textShown ? "" : option.modelData.text, option.modelData.tip].filter(line => line).join("<br>")
                ToolTip.visible: option.hovered && ToolTip.text !== ""
                ToolTip.delay: Kirigami.Units.toolTipDelay
            }
        }
    }
}
