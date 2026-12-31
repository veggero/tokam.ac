// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import Office as Office

// The buttons at the end of a dialog, in Plasma's order: what puts things back on the left, the answers on
// the right, the one that gives up last.
Item {
    id: root

    required property Office.DialogWindow dialog
    readonly property var shown: Office.DialogGlyphs.inOrder(root.dialog.buttons)
    readonly property var back: root.shown.filter(b => ["reset", "standard", "default", "resetall"].includes(b.name))
    readonly property var forth: root.shown.filter(b => !root.back.includes(b))

    visible: root.shown.length > 0
    implicitWidth: row.implicitWidth
    implicitHeight: visible ? row.implicitHeight + Kirigami.Units.largeSpacing * 2 + 1 : 0

    Kirigami.Separator { anchors { left: parent.left; right: parent.right; top: parent.top } }
    RowLayout {
        id: row
        anchors { fill: parent; margins: Kirigami.Units.largeSpacing; topMargin: Kirigami.Units.largeSpacing + 1; leftMargin: Kirigami.Units.largeSpacing * 2; rightMargin: anchors.leftMargin }
        spacing: Kirigami.Units.smallSpacing * 2
        Repeater { model: root.back; Answer {} }
        Item { Layout.fillWidth: true; Layout.minimumWidth: root.back.length > 0 ? Kirigami.Units.gridUnit : 0 }
        Repeater { model: root.forth; Answer {} }
        // Hidden where LibreOffice would not have the loading of a file given up, whatever the dialog is for.
        Button {
            visible: root.dialog.buttons.some(b => b.name === "cancel" && !b.visible)
            text: i18nc("@action:button", "Cancel")
            icon.name: "dialog-cancel"
            onClicked: root.dialog.close()
        }
    }

    component Answer: Button {
        required property Office.DialogControl modelData
        text: modelData.text
        icon.name: Office.DialogGlyphs.answers[modelData.name] ?? ""
        enabled: modelData.enabled
        visible: modelData.visible
        highlighted: modelData === root.dialog.defaultButton
        Accessible.description: modelData.tip
        Component.onCompleted: modelData.item = this
        onClicked: modelData.values.isToggle ? modelData.setChecked(!modelData.checked) : modelData.click()
    }
}
