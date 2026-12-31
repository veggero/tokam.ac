// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Layouts
import Office as Office

// The shadow of the objects selected, and what else is done to their edges.
Office.PanelSection {
    id: section

    required property Office.ObjectLook look
    readonly property var now: section.look.now
    title: i18nc("@title:group the shadow of a shape and the like", "Effects")
    name: "object.effects"

    component Number: Office.ObjectNumber { look: section.look }

    Office.ObjectSwitch {
        look: section.look
        name: "Shadow"
        text: i18nc("@option:check of a shape", "Shadow")
        // The one LibreOffice starts with is hard and opaque.
        onAsked: (wanted) => section.look.set(wanted && !section.now.ShadowBlur && !section.now.ShadowTransparence ? { Shadow: true, ShadowColor: 0, ShadowBlur: 250, ShadowTransparence: 60, ShadowXDistance: 100, ShadowYDistance: 150 } : { Shadow: wanted }, text)
    }
    readonly property bool shaded: section.now.Shadow === true
    Office.SettingRow {
        visible: section.shaded
        label: i18nc("@label of a shadow", "Color, blur")
        Office.ObjectColor { look: section.look; property: "ShadowColor"; title: i18nc("@action:undo", "Shadow Color") }
        Number { name: "ShadowBlur"; length: true; least: 0; title: i18nc("@action:undo", "Shadow Blur") }
    }
    Office.SettingRow {
        visible: section.shaded
        label: i18nc("@label how far a shadow is moved, across and down", "Right, down")
        Number { name: "ShadowXDistance"; length: true; title: i18nc("@action:undo", "Move the Shadow") }
        Number { name: "ShadowYDistance"; length: true; title: i18nc("@action:undo", "Move the Shadow") }
    }
    Office.SettingRow {
        visible: section.shaded
        label: i18nc("@label", "Transparency")
        Number { name: "ShadowTransparence"; unit: "%"; least: 0; most: 100; title: i18nc("@action:undo", "Shadow Transparency") }
    }
    Office.SwitchSetting {
        visible: section.now.GlowEffectRadius !== undefined
        text: i18nc("@option:check light around a shape", "Glow")
        on: (section.now.GlowEffectRadius ?? 1) > 0
        onAsked: (wanted) => section.look.set(wanted ? { GlowEffectRadius: 350, GlowEffectColor: section.now.GlowEffectColor || 0x3daee9, GlowEffectTransparency: section.now.GlowEffectTransparency || 40 } : { GlowEffectRadius: 0 }, text)
    }
    readonly property bool glowing: (section.now.GlowEffectRadius ?? 0) > 0
    Office.SettingRow {
        visible: section.glowing
        label: i18nc("@label of the light around a shape", "Color, size")
        Office.ObjectColor { look: section.look; property: "GlowEffectColor"; title: i18nc("@action:undo", "Glow Color") }
        Number { name: "GlowEffectRadius"; length: true; least: 0; title: i18nc("@action:undo", "Glow Size") }
    }
    Office.SettingRow {
        visible: section.glowing
        label: i18nc("@label", "Transparency")
        Number { name: "GlowEffectTransparency"; unit: "%"; least: 0; most: 100; title: i18nc("@action:undo", "Glow Transparency") }
    }
    Office.SettingRow {
        visible: section.now.SoftEdgeRadius !== undefined
        label: i18nc("@label how far in the edges of a shape fade", "Soft edges")
        Number { name: "SoftEdgeRadius"; length: true; least: 0; title: i18nc("@action:undo", "Soft Edges") }
    }
}
