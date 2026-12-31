// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import org.kde.kirigami as Kirigami
import Office as Office

// A menu entry for one of LibreOffice's commands, as CommandButton is its button.
MenuItem {
    id: item

    property string command
    property var arguments: ({})
    property Office.OfficeDocument document: Office.Editing.document
    readonly property int kind: item.document ? item.document.kind : Office.OfficeDocument.Text
    property string label: Office.CommandCatalog.ready ? Office.CommandCatalog.label(item.command, item.kind) : ""
    readonly property alias status: status
    // Runs the command, unless something else is wanted.
    property var run: () => Office.Editing.editor.run(item.command, item.arguments)
    // The key does it without arguments.
    readonly property string keyText: Office.CommandCatalog.ready && !Object.keys(item.arguments).length ? Office.CommandCatalog.key(item.command, item.kind) : ""

    Office.OfficeCommand {
        id: status
        document: item.document
        name: item.command
    }

    text: item.label
    icon.name: Office.CommandIcons.of(item.command)
    enabled: status.enabled
    checkable: status.checked
    checked: status.checked
    Binding { target: item; property: item.mirrored ? "leftPadding" : "rightPadding"; value: Office.MenuMeasures.end + keyLabel.implicitWidth + Kirigami.Units.gridUnit; when: item.keyText !== "" }
    onTriggered: item.run()

    Label {
        id: keyLabel
        visible: item.keyText !== ""
        text: item.keyText
        x: item.mirrored ? Office.MenuMeasures.end : item.width - width - Office.MenuMeasures.end
        anchors.verticalCenter: parent.verticalCenter
        color: Kirigami.Theme.disabledTextColor
    }
}
