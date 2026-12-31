// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import org.kde.kirigami as Kirigami
import Office as Office

// A popup of LibreOffice's, at the control or the place in the document it belongs to.
Office.Popover {
    id: root

    required property Office.DialogWindow dialog
    // What it opens below of, or the command it opens beside.
    readonly property Item command: root.dialog.owner?.item?.item?.opener ?? null
    readonly property Item by: root.command ?? root.dialog.owner?.item ?? null
    property Item opener: null
    property bool ended: false

    popupType: Popup.Window
    padding: Kirigami.Units.largeSpacing
    margins: Kirigami.Units.smallSpacing
    closePolicy: Popup.CloseOnPressOutside | Popup.CloseOnEscape
    onClosed: if (!root.ended) { root.ended = true; root.dialog.close() }
    Component.onCompleted: {
        root.dialog.shownBy = root
        root.opener = root.command ?? root.by?.item ?? null
        if (root.opener?.open !== undefined) root.opener.open = true
    }
    // Once the one that another command had opened is gone: Wayland has one popup beside another only after it.
    Timer {
        interval: 0
        running: true
        onTriggered: {
            root.open()
            const first = root.dialog.startsAt()?.item?.item ?? box.nextItemInFocusChain()
            first.forceActiveFocus(Qt.PopupFocusReason)
        }
    }
    Component.onDestruction: if (root.opener?.open !== undefined) root.opener.open = false

    Column {
        spacing: Kirigami.Units.largeSpacing
        Office.DialogBox { id: box; control: root.dialog.content }
        // The answers of the ones that have some.
        Row {
            visible: root.dialog.buttons.length > 0
            anchors.right: parent.right
            spacing: Kirigami.Units.smallSpacing
            Repeater {
                model: root.dialog.buttons
                Button { required property Office.DialogControl modelData; text: modelData.text; enabled: modelData.enabled; onClicked: modelData.click() }
            }
        }
    }
}
