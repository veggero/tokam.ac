// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import Office as Office

// A button for one of LibreOffice's commands: its icon, its words, its key and
// its state all follow the command. `command` alone is enough:
//   CommandButton { command: "Bold" }
//   CommandButton { command: "InsertTable"; labelled: true }
Office.ToggleButton {
    id: button

    property string command
    property var arguments: ({})
    property Office.OfficeDocument document: Office.Editing.document
    readonly property int kind: button.document ? button.document.kind : Office.OfficeDocument.Text
    // Words beside the icon, for what an icon alone does not say.
    property bool labelled: false
    // LibreOffice's own words, unless given.
    property string label: Office.CommandCatalog.ready ? Office.CommandCatalog.label(button.command, button.kind).replace("…", "") : ""
    property string tip: Office.CommandCatalog.ready ? Office.CommandCatalog.tip(button.command, button.kind) : ""
    readonly property alias status: status
    // Runs the command, unless something else is wanted.
    property var run: () => Office.Editing.editor.run(button.command, button.arguments)

    Office.OfficeCommand {
        id: status
        document: button.document
        name: button.command
    }

    enabled: status.enabled
    on: status.checked
    icon.name: Office.CommandIcons.of(button.command)
    text: button.label
    display: button.labelled ? AbstractButton.TextBesideIcon : AbstractButton.IconOnly
    ToolTip.text: button.tip || button.label
    onClicked: button.run()
}
