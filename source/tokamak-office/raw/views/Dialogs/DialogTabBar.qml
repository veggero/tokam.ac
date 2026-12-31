// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import org.kde.kirigami as Kirigami
import Office as Office

// The tabs of a dialog's pages.
TabBar {
    id: bar

    required property Office.DialogControl pages
    // The tab shown is wider at its foot, which must not leave the bar.
    leftPadding: Kirigami.Units.largeSpacing
    currentIndex: bar.pages.page
    onCurrentIndexChanged: if (currentIndex >= 0 && currentIndex !== bar.pages.page) bar.pages.showPage(currentIndex)
    Connections {
        target: bar.pages
        function onPageChanged() { bar.currentIndex = bar.pages.page }
    }
    Repeater {
        model: bar.pages.values.tabs
        TabButton {
            required property var modelData
            // The arrows go along them.
            focusPolicy: checked ? Qt.StrongFocus : Qt.ClickFocus
            text: modelData.text.replace("~", "")
        }
    }
}
