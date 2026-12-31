// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import org.kde.kirigami as Kirigami

// One icon of a set of conditional formatting, of Office.RuleWords.icons.
Text {
    required property var icon
    property bool small: false
    // As a sign, not as an emoji.
    text: icon.sign + "︎"
    color: icon.color
    font.pixelSize: Math.round(Kirigami.Units.gridUnit * (small ? 0.46 : 0.62))
    Accessible.ignored: true
}
