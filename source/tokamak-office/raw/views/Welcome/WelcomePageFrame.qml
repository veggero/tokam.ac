// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import Office as Office

// A page of the welcome screen: a column of sections with the page's margins,
// scrolling when it is taller than the window.
Office.SteadyScrollView {
    id: root

    default property alias content: column.data
    // On a large screen it stays readable, in the middle.
    property real maximumContentWidth: Kirigami.Units.gridUnit * 80
    readonly property real margin: Kirigami.Units.gridUnit

    // To whatever Tab moves to.
    Office.FocusReveal { flickable: root.contentItem }

    contentWidth: availableWidth

    Item {
        width: root.availableWidth
        implicitHeight: column.implicitHeight + root.margin * 2

        ColumnLayout {
            id: column
            x: Math.max(root.margin, (parent.width - root.maximumContentWidth) / 2)
            y: root.margin
            width: parent.width - x * 2
            spacing: Kirigami.Units.largeSpacing
        }
    }
}
