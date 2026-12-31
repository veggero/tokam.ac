// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import org.kde.kirigami as Kirigami
import Office as Office

// Several lines of text of a dialog.
ScrollView {
    id: root

    required property Office.DialogControl control
    // LibreOffice says "cursor" of the ones that can be typed in.
    readonly property bool written: root.control.values.cursor !== false && root.control.values.cursor !== "false"
    // Lines break at its edge, and the bar has its room before there is something to scroll.
    ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
    rightPadding: area.contentHeight + area.topPadding + area.bottomPadding > root.height + 1 ? ScrollBar.vertical.implicitWidth : 0
    bottomPadding: 0
    implicitWidth: Kirigami.Units.gridUnit * 18
    implicitHeight: Math.max(Kirigami.Units.gridUnit * 4, Math.min(Kirigami.Units.gridUnit * 9, area.contentHeight + Kirigami.Units.gridUnit))

    TextArea {
        id: area
        text: root.control.text
        readOnly: !root.written
        wrapMode: TextEdit.Wrap
        Accessible.name: root.control.label
        Accessible.description: root.control.tip
        // Typed, and not put there: only then does the text differ.
        onTextChanged: if (area.activeFocus && area.text !== root.control.text) root.control.write(area.text)
        onActiveFocusChanged: if (area.activeFocus) root.control.focused(); else root.control.finish()
        // Tab goes on, as in the fields of one line.
        Keys.onTabPressed: area.nextItemInFocusChain(true).forceActiveFocus(Qt.TabFocusReason)
        Keys.onBacktabPressed: area.nextItemInFocusChain(false).forceActiveFocus(Qt.BacktabFocusReason)
    }
}
