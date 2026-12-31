// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import org.kde.kirigami as Kirigami
import Office as Office

// A link of a dialog.
Kirigami.LinkButton {
    required property Office.DialogControl control
    text: control.plainText
    elide: Text.ElideRight
    Accessible.description: control.tip
    onClicked: control.send("click")
}
