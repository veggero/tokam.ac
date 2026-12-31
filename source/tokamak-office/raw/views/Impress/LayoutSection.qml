// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import Office as Office

// How things are laid out on the slides picked.
Office.PanelSection {
    id: section

    required property Office.Slides slides
    title: i18nc("@title:group of a slide", "Layout")
    name: "slide.layout"
    readonly property int current: {
        const all = section.slides.picked.map(at => section.slides.all[at]?.layout)
        return all.every(one => one === all[0]) ? all[0] ?? -1 : -1
    }

    GridLayout {
        columns: 3
        rowSpacing: Kirigami.Units.largeSpacing
        columnSpacing: Kirigami.Units.largeSpacing
        uniformCellWidths: true
        Layout.fillWidth: true
        Repeater {
            model: Office.SlideLayouts.all
            ToolButton {
                id: tile
                required property var modelData
                readonly property bool current: tile.modelData.id === section.current
                Layout.fillWidth: true
                implicitHeight: Math.round(width * 9 / 16)
                padding: 0
                flat: tile.current
                checkable: tile.current
                checked: tile.current
                onClicked: { checked = Qt.binding(() => tile.current); section.slides.layOut(tile.modelData.id) }
                Accessible.name: tile.modelData.text
                contentItem: Office.LayoutPicture { layout: tile.modelData; current: tile.current }
                ToolTip.text: tile.modelData.text
                ToolTip.visible: hovered
                ToolTip.delay: Kirigami.Units.toolTipDelay
            }
        }
    }
}
