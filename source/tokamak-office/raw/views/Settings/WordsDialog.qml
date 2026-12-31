// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import Office as Office

// The words the spelling checker was told are right: more added, others taken out.
Kirigami.Dialog {
    id: dialog

    property var words: []
    // Kept at each change: there is nothing to apply.
    signal wordsChosen(var words)

    title: i18nc("@title:window", "Your Dictionary")
    parent: Overlay.overlay
    preferredWidth: Kirigami.Units.gridUnit * 22
    preferredHeight: Kirigami.Units.gridUnit * 20
    standardButtons: Kirigami.Dialog.Close
    padding: 0
    onOpened: field.forceActiveFocus()

    function add() {
        const word = field.text.trim()
        if (word === "" || /\s/.test(word) || dialog.words.includes(word)) return
        dialog.wordsChosen(dialog.words.concat(word))
        field.clear()
    }

    ColumnLayout {
        spacing: 0
        RowLayout {
            Layout.fillWidth: true
            Layout.margins: Kirigami.Units.largeSpacing
            spacing: Kirigami.Units.smallSpacing
            TextField {
                id: field
                Layout.fillWidth: true
                placeholderText: i18n("New word")
                onAccepted: dialog.add()
                Keys.onReturnPressed: dialog.add()
            }
            Button {
                text: i18n("Add")
                icon.name: "list-add"
                enabled: field.text.trim() !== "" && !/\s/.test(field.text.trim()) && !dialog.words.includes(field.text.trim())
                onClicked: dialog.add()
            }
        }
        Kirigami.Separator { Layout.fillWidth: true }
        ScrollView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            // The dialog leaves no more than is asked for: nothing without words, and the field scrolls away with many.
            Layout.preferredHeight: Kirigami.Units.gridUnit * 11
            ListView {
                id: list
                model: dialog.words
                clip: true
                delegate: ItemDelegate {
                    id: row
                    required property string modelData
                    required property int index
                    width: ListView.view.width
                    hoverEnabled: true
                    down: false
                    contentItem: RowLayout {
                        Label { Layout.fillWidth: true; text: row.modelData; elide: Text.ElideRight }
                        Office.TipToolButton {
                            icon.name: "edit-delete-remove"
                            display: AbstractButton.IconOnly
                            text: i18n("Remove “%1”", row.modelData)
                            onClicked: dialog.wordsChosen(dialog.words.filter(w => w !== row.modelData))
                        }
                    }
                }
                Kirigami.PlaceholderMessage {
                    anchors.centerIn: parent
                    width: parent.width - Kirigami.Units.gridUnit * 4
                    visible: list.count === 0
                    icon.name: "tools-check-spelling"
                    text: i18n("No words yet")
                }
            }
        }
    }
}
