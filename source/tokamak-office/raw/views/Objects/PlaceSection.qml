// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtCore
import QtQuick.Layouts
import Office as Office

// Where the objects selected are, how large and how turned.
Office.PanelSection {
    id: section

    required property Office.ObjectLook look
    readonly property var now: section.look.now
    title: i18nc("@title:group of an object", "Position and Size")
    name: "object.place"

    component Number: Office.ObjectNumber { look: section.look }

    Settings { id: kept; category: "Objects"; property bool keepsRatio: false }

    // One side, and the other with it where the proportions are kept.
    component Side: Office.ObjectNumber {
        id: side
        look: section.look
        name: "Size"
        length: true
        least: 10
        onValueEdited: (value) => {
            const other = side.part === "Width" ? "Height" : "Width", now = section.now.Size
            const given = Math.round(value * side.one)
            if (!kept.keepsRatio || !now || !now[side.part]) return
            section.look.set({ Size: { [side.part]: given, [other]: Math.round(now[other] * given / now[side.part]) } }, side.title)
        }
    }

    Office.SettingRow {
        // One in a line of text has none of its own.
        visible: section.now.Place !== undefined
        label: i18nc("@label where an object is on the page", "Left, top")
        Number { name: "Place"; part: "X"; length: true; title: i18nc("@action:undo", "Move") }
        Number { name: "Place"; part: "Y"; length: true; title: i18nc("@action:undo", "Move") }
    }
    Office.SettingRow {
        label: i18nc("@label of an object", "Width, height")
        Side { part: "Width"; title: i18nc("@action:undo", "Width") }
        Side { part: "Height"; title: i18nc("@action:undo", "Height") }
    }
    Office.SwitchSetting { text: i18nc("@option:check", "Keep proportions"); on: kept.keepsRatio; onAsked: (wanted) => kept.keepsRatio = wanted }
    Office.SettingRow {
        visible: section.now.RotateAngle !== undefined && !["chart", "object"].includes(section.look.kind)
        label: i18nc("@label how an object is turned", "Rotation")
        Number { name: "RotateAngle"; per: 100; unit: "°"; decimals: 0; least: 0; most: 36000; title: i18nc("@action:undo", "Rotation") }
        Office.MiniButton { icon.name: "object-flip-horizontal"; tip: i18nc("@info:tooltip", "Flip left to right"); onClicked: section.look.run("FlipHorizontal") }
        Office.MiniButton { icon.name: "object-flip-vertical"; tip: i18nc("@info:tooltip", "Flip top to bottom"); onClicked: section.look.run("FlipVertical") }
    }
    Office.SettingRow {
        visible: section.now.CornerRadius !== undefined
        label: i18nc("@label how round the corners of a box are", "Corner radius")
        Number { name: "CornerRadius"; length: true; least: 0; title: i18nc("@action:undo", "Corner Radius") }
    }
    Office.ObjectSwitch { visible: section.now.MoveProtect !== undefined; look: section.look; name: "MoveProtect"; text: i18nc("@option:check of an object", "Lock position") }
    Office.ObjectSwitch { visible: section.now.SizeProtect !== undefined; look: section.look; name: "SizeProtect"; text: i18nc("@option:check of an object", "Lock size") }
}
