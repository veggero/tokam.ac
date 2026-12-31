// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import Office as Office

// A button of a dialog that opens a menu, or something to pick from: a colour, a date, a line style.
// What is picked is on it, as on a combo box.
Button {
    id: root

    required property Office.DialogControl control
    readonly property string sign: Office.DialogGlyphs.of(root.control)
    readonly property var entries: root.control.values.menu ?? []
    readonly property bool iconOnly: root.sign !== "" && root.control.plainText === ""
    // Its popup is open.
    property bool open: false

    down: pressed || root.open || menu.item?.visible
    Accessible.name: [root.control.label, root.control.label === root.control.plainText ? "" : root.control.plainText].filter(t => t).join(", ")
    Accessible.description: root.control.tip
    ToolTip.text: Office.DialogGlyphs.tip(root.control)
    ToolTip.visible: root.hovered && ToolTip.text !== "" && !root.down
    ToolTip.delay: Kirigami.Units.toolTipDelay
    onClicked: {
        if (root.entries.length === 0) return root.control.send("toggle")
        menu.active = true
        menu.item.popup(root, 0, root.height)
    }
    Keys.onDownPressed: root.clicked()

    contentItem: RowLayout {
        spacing: Kirigami.Units.smallSpacing * 1.5
        Kirigami.Icon {
            visible: root.sign !== ""
            source: root.sign
            implicitWidth: Kirigami.Units.iconSizes.small
            implicitHeight: implicitWidth
        }
        // The colour it is for; the automatic one is only its edge.
        Rectangle {
            visible: root.control.swatch.valid
            implicitWidth: Kirigami.Units.iconSizes.small * 1.5
            implicitHeight: Kirigami.Units.iconSizes.small
            radius: Kirigami.Units.cornerRadius / 2
            color: root.control.swatch
            border.color: Qt.alpha(Kirigami.Theme.textColor, 0.3)
        }
        Image {
            visible: root.sign === "" && root.control.picture !== "" && !root.control.swatch.valid
            source: visible ? root.control.picture : ""
            fillMode: Image.PreserveAspectFit
            Layout.maximumHeight: Kirigami.Units.iconSizes.smallMedium
        }
        Label {
            visible: !root.iconOnly
            text: root.control.plainText
            elide: Text.ElideRight
            Layout.fillWidth: true
            Layout.minimumWidth: Kirigami.Units.gridUnit * 3
        }
        Kirigami.Icon {
            source: "arrow-down"
            implicitWidth: Kirigami.Units.iconSizes.small
            implicitHeight: implicitWidth
            opacity: 0.7
        }
    }

    Loader {
        id: menu
        active: false
        sourceComponent: Menu {
            id: list
            Instantiator {
                model: root.entries
                delegate: Item {
                    required property var modelData
                }
                onObjectAdded: (index, object) => {
                    const entry = object.modelData
                    if (!entry.text && !entry.id) return list.addItem(line.createObject(list.contentItem))
                    list.addItem(choice.createObject(list.contentItem, { entry: entry }))
                }
            }
            Component { id: line; MenuSeparator {} }
            Component {
                id: choice
                MenuItem {
                    property var entry
                    text: entry.text.replace("~", "&")
                    enabled: entry.enabled !== false
                    checkable: entry.checked !== undefined
                    checked: entry.checked === true
                    onTriggered: root.control.send("select", entry.id)
                }
            }
        }
    }
}
