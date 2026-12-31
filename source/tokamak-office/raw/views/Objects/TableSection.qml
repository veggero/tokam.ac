// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import Office as Office

// The style of the table selected, and which of its rows and columns stand out.
Office.PanelSection {
    id: section

    required property Office.ObjectLook look
    title: i18nc("@title:group", "Table Style")
    name: "object.table"

    Office.OfficeQuery { id: styles; document: section.look.document; script: "objects.tableStyles"; follows: Office.OfficeQuery.Nothing; active: section.visible }
    Office.OfficeQuery { id: used; document: section.look.document; script: "objects.tableStyle"; active: section.visible }
    readonly property var colors: ({
        "default": i18nc("a style of tables", "Plain"), "black-dark": i18nc("a style of tables", "Black"), "black-gray": i18nc("a style of tables", "Black on Gray"), "blue-dark": i18nc("a style of tables", "Blue"), "blue-gray": i18nc("a style of tables", "Blue on Gray"),
        "orange-dark": i18nc("a style of tables", "Orange"), "orange-gray": i18nc("a style of tables", "Orange on Gray"), "teal-dark": i18nc("a style of tables", "Teal"), "teal-gray": i18nc("a style of tables", "Teal on Gray"),
        "magenta-dark": i18nc("a style of tables", "Magenta"), "magenta-gray": i18nc("a style of tables", "Magenta on Gray")
    })

    GridLayout {
        Layout.fillWidth: true
        columns: 4
        columnSpacing: Kirigami.Units.smallSpacing
        rowSpacing: Kirigami.Units.smallSpacing
        Repeater {
            model: styles.value ?? []
            Office.GalleryTile {
                id: tile
                required property var modelData
                text: section.colors[modelData.name] ?? modelData.name
                checked: used.value?.name === modelData.name
                Layout.fillWidth: true
                Layout.preferredHeight: Kirigami.Units.gridUnit * 2.2
                onClicked: {
                    used.expect({ name: modelData.name })
                    section.look.document.call("objects.setTableStyle", { name: modelData.name, title: i18nc("@action:undo", "Table Style") }, () => used.refresh())
                }
                contentItem: Office.TableStylePicture { style: tile.modelData }
            }
        }
    }
    Office.ObjectSwitch { look: section.look; name: "UseFirstRowStyle"; text: i18nc("@option:check of a table", "Header row") }
    Office.ObjectSwitch { look: section.look; name: "UseLastRowStyle"; text: i18nc("@option:check of a table", "Total row") }
    Office.ObjectSwitch { look: section.look; name: "UseBandingRowStyle"; text: i18nc("@option:check of a table: every other row in another color", "Banded rows") }
    Office.ObjectSwitch { look: section.look; name: "UseFirstColumnStyle"; text: i18nc("@option:check of a table", "First column") }
    Office.ObjectSwitch { look: section.look; name: "UseLastColumnStyle"; text: i18nc("@option:check of a table", "Last column") }
    Office.ObjectSwitch { look: section.look; name: "UseBandingColumnStyle"; text: i18nc("@option:check of a table: every other column in another color", "Banded columns") }
}
