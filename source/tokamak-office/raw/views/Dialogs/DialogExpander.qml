// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import Office as Office

// A part of a dialog that folds.
ColumnLayout {
    id: root

    required property Office.DialogControl control
    readonly property Office.DialogControl heading: root.control.children.length > 1 ? root.control.children[0] : null
    // LibreOffice does not say whether it is open: what is in it is then not shown.
    property bool expanded: root.control.values.expanded !== undefined ? root.control.values.expanded === true || root.control.values.expanded === "true" : root.control.children.slice(1).some(c => c.visible)
    spacing: Office.SettingStyle.rowGap
    function toggle() {
        root.expanded = !root.expanded
        root.control.send("toggle")
    }

    Kirigami.ListSectionHeader {
        id: header
        Layout.fillWidth: true
        Layout.leftMargin: -leftPadding
        text: (root.heading?.plainText || root.control.plainText || root.control.label).replace(/[:\uff1a]\s*$/, "")
        focusPolicy: Qt.StrongFocus
        hoverEnabled: true
        Accessible.role: Accessible.Button
        Accessible.checkable: true
        Accessible.checked: root.expanded
        Accessible.onPressAction: root.toggle()
        Keys.onSpacePressed: root.toggle()
        // On top, as its contents would take the click.
        TapHandler { onTapped: root.toggle() }
        Kirigami.Icon {
            source: "arrow-down"
            implicitWidth: Kirigami.Units.iconSizes.small
            implicitHeight: implicitWidth
            color: Kirigami.Theme.disabledTextColor
            rotation: root.expanded ? 0 : -90
            Behavior on rotation { NumberAnimation { duration: Kirigami.Units.shortDuration } }
        }
    }
    Repeater {
        model: root.control.parts
        delegate: Office.DialogItem {
            required property Office.DialogControl part
            control: part
            visible: root.expanded && part.visible && part !== root.heading
        }
    }
}
