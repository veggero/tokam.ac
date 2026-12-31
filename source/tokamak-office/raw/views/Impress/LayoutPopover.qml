// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import org.kde.kirigami as Kirigami
import Office as Office

// The layouts of a slide, to pick one.
Office.GalleryPopover {
    id: root

    columns: 3
    tileWidth: Kirigami.Units.gridUnit * 6.5
    sections: [{ title: "", entries: Office.SlideLayouts.all }, { title: i18nc("@title:group layouts of slides", "Text From Top to Bottom"), entries: Office.SlideLayouts.vertical }]
    picture: Component {
        Kirigami.ShadowedRectangle {
            readonly property var entry: parent?.entry ?? null
            width: Kirigami.Units.gridUnit * 5
            height: width * 9 / 16
            radius: 4
            color: Kirigami.Theme.backgroundColor
            border.width: 1
            border.color: Kirigami.ColorUtils.linearInterpolation(Kirigami.Theme.backgroundColor, Kirigami.Theme.textColor, 0.2)
            Office.LayoutPicture { anchors.fill: parent; layout: parent.entry }
        }
    }
}
