// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import org.kde.kirigami as Kirigami

// A panel's list of rows, as the bin and the node tree show theirs: a row
// added slides in from the left as it fades in, one removed fades out, and
// the rows after it glide to their new places.
ListView {
    add: Transition {
        NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Kirigami.Units.longDuration; easing.type: Easing.OutCubic }
        NumberAnimation { property: "x"; from: -Kirigami.Units.smallSpacing * 2; to: 0; duration: Kirigami.Units.longDuration; easing.type: Easing.OutCubic }
    }
    remove: Transition {
        NumberAnimation { property: "opacity"; to: 0; duration: Kirigami.Units.shortDuration }
    }
    displaced: Transition {
        NumberAnimation { property: "y"; duration: Kirigami.Units.longDuration; easing.type: Easing.OutCubic }
        NumberAnimation { property: "opacity"; to: 1; duration: Kirigami.Units.shortDuration }
    }
}
