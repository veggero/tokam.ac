// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

pragma Singleton

import QtQuick
import QtQuick.Controls

// The room the style leaves at the ends of a menu's entries, for the ones that put a key there.
QtObject {
    readonly property MenuItem entry: MenuItem { text: "A"; icon.name: "edit-copy" }
    readonly property real start: Math.max(entry.leftPadding, entry.padding)
    readonly property real end: Math.max(entry.rightPadding, entry.padding)
}
