// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Office as Office

// How the pictures selected are shown.
Office.PanelSection {
    id: section

    required property Office.ObjectLook look
    readonly property var now: section.look.now
    title: i18nc("@title:group", "Picture")
    name: "object.picture"

    component Number: Office.ObjectNumber { look: section.look }
    component Share: Office.ObjectNumber { look: section.look; unit: "%"; least: -100; most: 100 }

    Office.SettingRow {
        label: i18nc("@label:listbox the colors of a picture", "Colors")
        Office.ObjectChoice {
            look: section.look
            name: "GraphicColorMode"
            title: i18nc("@action:undo", "Colors of the Picture")
            choices: [["STANDARD", i18nc("@item the colors of a picture", "As they are")], ["GREYS", i18nc("@item the colors of a picture", "Grays")], ["MONO", i18nc("@item the colors of a picture", "Black and white")], ["WATERMARK", i18nc("@item the colors of a picture", "Watermark")]]
        }
    }
    Office.SettingRow { label: i18nc("@label of a picture", "Brightness"); Share { name: "AdjustLuminance"; title: i18nc("@action:undo", "Brightness") } }
    Office.SettingRow { label: i18nc("@label of a picture", "Contrast"); Share { name: "AdjustContrast"; title: i18nc("@action:undo", "Contrast") } }
    Office.SettingRow { label: i18nc("@label of a picture", "Red"); Share { name: "AdjustRed"; title: i18nc("@action:undo", "Red") } }
    Office.SettingRow { label: i18nc("@label of a picture", "Green"); Share { name: "AdjustGreen"; title: i18nc("@action:undo", "Green") } }
    Office.SettingRow { label: i18nc("@label of a picture", "Blue"); Share { name: "AdjustBlue"; title: i18nc("@action:undo", "Blue") } }
    Office.SettingRow {
        label: i18nc("@label", "Transparency")
        Number { name: "Transparency"; unit: "%"; least: 0; most: 100; title: i18nc("@action:undo", "Transparency") }
    }
    Office.SettingRow {
        label: i18nc("@label what is cut off a picture", "Crop width")
        Number { name: "GraphicCrop"; part: "Left"; length: true; title: i18nc("@action:undo", "Crop") }
        Number { name: "GraphicCrop"; part: "Right"; length: true; title: i18nc("@action:undo", "Crop") }
    }
    Office.SettingRow {
        label: i18nc("@label what is cut off a picture", "Crop height")
        Number { name: "GraphicCrop"; part: "Top"; length: true; title: i18nc("@action:undo", "Crop") }
        Number { name: "GraphicCrop"; part: "Bottom"; length: true; title: i18nc("@action:undo", "Crop") }
    }
    Button {
        text: i18nc("@action:button a picture as large as it was made, with all of its colors", "Reset Picture")
        icon.name: "edit-reset"
        Layout.fillWidth: true
        onClicked: section.look.ask("resetPicture", { title: text })
    }
}
