// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import org.kde.kirigami as Kirigami
import Office as Office

// A window only LibreOffice can draw: its picture, with the pointer and the keys going to it.
ApplicationWindow {
    id: root

    required property Office.DialogWindow dialog

    title: root.dialog.title
    flags: Qt.Dialog
    width: Math.max(1, root.dialog.size.width)
    height: Math.max(1, root.dialog.size.height)
    onClosing: (close) => { close.accepted = false; root.dialog.close() }
    Component.onCompleted: { root.dialog.shownBy = root; root.visible = true }

    Office.DialogPainting {
        anchors.fill: parent
        focus: true
        dialog: root.dialog
        document: Office.Editing.document
    }
}
