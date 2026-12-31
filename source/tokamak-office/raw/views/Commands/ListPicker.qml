// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import Office as Office

// The marks a list may have, to pick one: bullets or numbers, in LibreOffice's own order.
Office.Popover {
    id: root

    // "SetBullet" or "SetNumber", which take the place in the list, from 1.
    property string command
    property var model: []
    padding: Kirigami.Units.smallSpacing * 2

    function pick(index) {
        const values = {}
        values[root.command] = { type: "unsigned short", value: index }
        Office.Editing.document.run(root.command, values)
        root.close()
        Office.Editing.view?.forceActiveFocus()
    }

    ColumnLayout {
        spacing: Kirigami.Units.smallSpacing
        GridLayout {
            columns: 4
            rowSpacing: Kirigami.Units.smallSpacing
            columnSpacing: Kirigami.Units.smallSpacing
            Repeater {
                model: root.model
                Button {
                    id: choice
                    required property int index
                    required property string modelData
                    implicitWidth: Kirigami.Units.gridUnit * 3.4
                    implicitHeight: Kirigami.Units.gridUnit * 2.8
                    Accessible.name: choice.modelData
                    onClicked: root.pick(choice.index + 1)
                    // Two lines of a list, as it would look.
                    contentItem: Item {
                        Column {
                            anchors.centerIn: parent
                            spacing: 2
                            Repeater {
                                model: 2
                                Row {
                                    required property int index
                                    spacing: Kirigami.Units.smallSpacing
                                    Label {
                                        text: choice.modelData.replace(/[1IAai]/, mark => index === 0 ? mark : ({ "1": "2", "I": "II", "A": "B", "a": "b", "i": "ii" })[mark])
                                        width: Kirigami.Units.gridUnit
                                        font: Kirigami.Theme.smallFont
                                        horizontalAlignment: Text.AlignRight
                                    }
                                    Rectangle {
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: Kirigami.Units.gridUnit
                                        height: 2
                                        radius: 1
                                        color: Kirigami.Theme.textColor
                                        opacity: 0.35
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
        Office.CommandButton {
            command: "OutlineBullet"
            labelled: true
            label: i18n("Bullets and Numbering…")
            Layout.fillWidth: true
            run: () => { root.close(); status.trigger() }
        }
    }
}
