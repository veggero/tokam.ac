// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import Office as Office

// Work a session that ended badly left behind, one message each, offered back
// before anything else: documents never saved, and saved ones with work
// their file does not have.
ColumnLayout {
    id: root

    // DocumentSession.leftBehind()'s.
    required property var recoveries
    // The latest few, until all are asked for.
    property bool all: false
    readonly property int few: 3
    signal restoreRequested(var entry)
    signal discarded()

    visible: root.recoveries.length > 0
    spacing: Kirigami.Units.smallSpacing

    Office.ConfirmDialog {
        id: discardDialog
        // The one being discarded.
        property var entry: null
        title: i18n("Discard the recovered work?")
        subtitle: !discardDialog.entry ? "" : String(discardDialog.entry.document) === ""
            ? i18n("“%1” was never saved. Discarding deletes it.", discardDialog.entry.name)
            : i18n("The autosave of “%1” is deleted. The saved document stays as it is.", discardDialog.entry.name)
        confirmText: i18n("Discard")
        confirmIcon: "edit-delete"
        onConfirmed: {
            Office.Recovery.discard(discardDialog.entry.recovery)
            root.discarded()
        }
    }

    Kirigami.ListSectionHeader {
        leftPadding: 0
        Layout.fillWidth: true
        text: i18n("Work That Was Not Saved")
    }
    Repeater {
        model: root.all ? root.recoveries : root.recoveries.slice(0, root.few)
        Kirigami.InlineMessage {
            id: message
            required property var modelData
            objectName: "recoveredWork"
            Layout.fillWidth: true
            visible: true
            type: Kirigami.MessageType.Warning
            icon.name: Office.FileFormats.iconName(modelData.kind)
            text: i18n("Tokamak Office closed before “%1” was saved. It was kept at %2.", modelData.name.replace(/&/g, "&amp;").replace(/</g, "&lt;"),
                       modelData.when.toLocaleString(Qt.locale(), Locale.ShortFormat))
            actions: [
                Kirigami.Action {
                    text: i18n("Restore")
                    icon.name: "document-revert"
                    onTriggered: root.restoreRequested(message.modelData)
                },
                Kirigami.Action {
                    text: i18n("Discard…")
                    icon.name: "edit-delete"
                    onTriggered: { discardDialog.entry = message.modelData; discardDialog.open() }
                }
            ]
        }
    }
    ToolButton {
        visible: !root.all && root.recoveries.length > root.few
        text: i18np("Show %1 More", "Show %1 More", root.recoveries.length - root.few)
        icon.name: "arrow-down"
        onClicked: root.all = true
    }
}
