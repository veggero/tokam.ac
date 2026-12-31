// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import Office as Office

// The one thing an effect has of its own: { kind, value }, a colour or two, how much it grows, turns or fades.
Office.SettingRow {
    id: root

    property var option: null
    signal picked(var value, bool plays)
    readonly property string kind: root.option?.value !== null ? root.option?.kind ?? "" : ""

    label: ({
        color: i18nc("@label of an effect", "Color"), scale: i18nc("@label of an effect", "Font size"), font: i18nc("@label of an effect", "Font"), style: i18nc("@label of an effect", "Style"),
        angle: i18nc("@label of an effect", "Turn"), transparency: i18nc("@label of an effect", "Transparency"), size: i18nc("@label of an effect", "Size")
    })[root.kind] ?? ""

    Repeater {
        model: root.kind === "color" ? [].concat(root.option.value).filter(color => color !== null).length : 0
        Office.ColorBox {
            required property int index
            readonly property bool two: Array.isArray(root.option?.value)
            Layout.fillWidth: true
            color: (two ? root.option.value[index] : root.option?.value) ?? 0
            name: two ? index ? i18n("Second color") : i18n("First color") : i18n("Color")
            onPicked: (color) => root.picked(two ? index ? [null, color] : [color, null] : color, true)
        }
    }
    Office.PopupField {
        visible: root.kind === "font"
        text: visible ? root.option.value : ""
        font.family: visible && root.option.value ? root.option.value : Kirigami.Theme.defaultFont.family
        popup: Office.FontPopup {
            family: root.kind === "font" ? root.option.value : ""
            onFamilyPicked: (family) => root.picked(family, true)
        }
    }
    Repeater {
        model: root.kind === "style" ? [{ id: "bold", icon: "format-text-bold", text: i18n("Bold") }, { id: "italic", icon: "format-text-italic", text: i18n("Italic") }, { id: "underline", icon: "format-text-underline", text: i18n("Underline") }] : []
        ToolButton {
            id: toggle
            required property var modelData
            display: AbstractButton.IconOnly
            text: modelData.text
            icon.name: modelData.icon
            checkable: true
            ToolTip.text: text
            ToolTip.visible: hovered
            Office.TickFollows {
                button: toggle
                on: root.option?.value?.[toggle.modelData.id] ?? false
                onAsked: (wanted) => root.picked(Object.assign({}, root.option.value, { [toggle.modelData.id]: wanted }), true)
            }
        }
    }
    Office.SettledValueBox {
        visible: root.kind === "angle"
        Layout.fillWidth: true
        format: ({ unit: "°", step: 5 })
        stored: visible ? root.option.value : 0
        onSettled: (value) => root.picked(value, true)
    }
    Office.SettledValueBox {
        visible: root.kind === "scale" || root.kind === "transparency"
        Layout.fillWidth: true
        from: 0
        to: root.kind === "scale" ? NaN : 1
        format: ({ unit: "%", scale: 100, step: 0.05 })
        stored: visible ? root.option.value : 0
        onSettled: (value) => root.picked(value, true)
    }
    // It grows by so much; in full, it is so large.
    Repeater {
        model: root.kind === "size" ? 2 : 0
        Office.SettledValueBox {
            required property int index
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            from: 0
            format: ({ unit: "%", scale: 100, step: 0.05 })
            stored: 1 + (root.option?.value[index] ?? 0)
            Accessible.name: index ? i18n("Height") : i18n("Width")
            onSettled: (value) => root.picked(root.option.value.map((old, i) => i === index ? value - 1 : old), true)
        }
    }
}
