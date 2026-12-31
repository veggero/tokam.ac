// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import Office as Office

// A tool button lit while `on`, a state kept elsewhere: a click asks for a change,
// and the button follows once it is made. It never takes the keys from the document.
Office.TipToolButton {
    id: button

    property bool on: false
    // The style draws only a checkable one as checked.
    checkable: button.on
    checked: button.on
    focusPolicy: Qt.TabFocus
    onClicked: button.checked = Qt.binding(() => button.on)
}
