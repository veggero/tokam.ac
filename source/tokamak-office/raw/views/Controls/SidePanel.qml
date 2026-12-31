// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import Office as Office

// The panel at the right of a document: its sections one under the other.
Item {
    id: panel

    default property alias sections: column.data
    implicitWidth: Kirigami.Units.gridUnit * 16
    Office.SteadyScrollView {
        id: scroller
        anchors.fill: parent
        contentWidth: availableWidth
        ColumnLayout {
            id: column
            width: scroller.availableWidth
            spacing: 0
        }
    }
}
