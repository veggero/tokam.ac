// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import Office as Office

// A titled group of settings: the heading, then its rows on one card.
ColumnLayout {
    id: root

    property string title
    // A line under the title saying what the group has in common.
    property string note: ""
    default property alias rows: list.data

    Layout.fillWidth: true
    spacing: Kirigami.Units.smallSpacing

    Kirigami.ListSectionHeader {
        id: header
        Layout.fillWidth: true
        visible: root.title !== ""
        text: root.title
    }
    Office.MutedLabel {
        Layout.fillWidth: true
        Layout.leftMargin: header.leftPadding
        Layout.bottomMargin: Kirigami.Units.smallSpacing
        visible: root.note !== ""
        text: root.note
        wrapMode: Text.Wrap
    }
    Kirigami.AbstractCard {
        Layout.fillWidth: true
        // The rows bring their own margins at the sides, which line up with the title.
        leftPadding: 0
        rightPadding: 0
        topPadding: Kirigami.Units.smallSpacing
        bottomPadding: Kirigami.Units.smallSpacing
        contentItem: ColumnLayout {
            id: list
            spacing: 0
        }
    }
}
