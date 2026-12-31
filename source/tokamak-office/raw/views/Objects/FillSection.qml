// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import Office as Office

// What the objects selected are filled with.
Office.PanelSection {
    id: section

    required property Office.ObjectLook look
    readonly property string style: section.look.now.FillStyle ?? ""
    // Behind a slide: there is always something, so the most used are said in words, with a row of colors at hand.
    property bool behind: false
    property var used: []
    title: i18nc("@title:group what a shape is filled with", "Fill")
    name: "object.fill"

    component Number: Office.ObjectNumber { look: section.look }
    component Choice: Office.ObjectChoice { look: section.look }
    component Tint: Office.ObjectColor { look: section.look }

    readonly property var styles: section.behind ? [
        { id: "SOLID", text: i18nc("@option:radio what is behind a slide", "Color") },
        { id: "GRADIENT", text: i18nc("@option:radio what is behind a slide", "Gradient") },
        { id: "BITMAP", text: i18nc("@option:radio what is behind a slide", "Image") }
    ] : [
        { id: "NONE", icon: "edit-none", tip: i18nc("@info:tooltip no fill", "None") },
        { id: "SOLID", icon: "fill-color", tip: i18nc("@info:tooltip a fill", "Color") },
        { id: "GRADIENT", icon: "color-gradient", tip: i18nc("@info:tooltip a fill", "Gradient") },
        { id: "BITMAP", icon: "view-preview", tip: i18nc("@info:tooltip a fill", "Picture or Pattern") },
        { id: "HATCH", icon: "office-fill-hatch", tip: i18nc("@info:tooltip a fill", "Lines") }
    ]
    function pick(style) {
        const values = { FillStyle: style }, now = section.look.now
        // The first of its kind, for what never had one.
        if (style === "GRADIENT" && !now.FillGradientName) values.FillGradientName = Office.ObjectPresets.gradients[1].name
        if (style === "BITMAP" && !now.FillBitmapName) values.FillBitmapName = Office.ObjectPresets.textures[1].name
        if (style === "HATCH" && !((now.FillHatch?.Distance ?? 0) > 20)) values.FillHatch = { Distance: 200, Angle: 450 }
        section.look.set(values, i18nc("@action:undo", "Fill"))
    }
    Office.JoinedButtons {
        fill: true
        Layout.fillWidth: true
        Accessible.name: section.title
        model: section.styles
        currentIndex: section.styles.findIndex(one => one.id === (section.behind && section.style === "NONE" ? "SOLID" : section.style))
        onActivated: (index) => section.pick(section.styles[index].id)
    }

    Office.SwatchRow {
        visible: section.behind && ["SOLID", "NONE"].includes(section.style)
        Layout.fillWidth: true
        used: section.used
        current: section.style === "SOLID" ? section.look.now.FillColor ?? -1 : 0xffffff
        onPicked: (color) => section.look.set({ FillStyle: "SOLID", FillColor: color }, i18nc("@action:undo", "Fill Color"))
    }
    Office.SettingRow {
        visible: section.style === "SOLID"
        label: i18nc("@label", "Color")
        Tint { property: "FillColor"; command: "FillColor"; title: i18nc("@action:undo", "Fill Color") }
    }

    // ---- gradients
    readonly property var gradient: section.look.now.FillGradient ?? null
    readonly property var gradientStops: (section.gradient?.ColorStops ?? []).map(stop => [stop.StopOffset, String(Qt.rgba(stop.StopColor.Red, stop.StopColor.Green, stop.StopColor.Blue, 1))])
    readonly property var gradientShown: section.gradient ? {
        style: ({ RECT: "rectangular", ELLIPTICAL: "ellipsoid" })[section.gradient.Style] ?? section.gradient.Style.toLowerCase(),
        angle: section.gradient.Angle / 10, border: section.gradient.Border / 100, x: section.gradient.XOffset / 100, y: section.gradient.YOffset / 100, stops: section.gradientStops
    } : null
    function setStops(stops) {
        const number = (color) => { const c = Qt.color(color); return Math.round(c.r * 255) * 65536 + Math.round(c.g * 255) * 256 + Math.round(c.b * 255) }
        section.look.set({ FillGradient: {
            StartColor: number(stops[0][1]), EndColor: number(stops[stops.length - 1][1]),
            ColorStops: stops.map(([at, color]) => {
                const c = Qt.color(color)
                return { __type: "com.sun.star.awt.ColorStop", StopOffset: at, StopColor: { __type: "com.sun.star.rendering.RGBColor", Red: c.r, Green: c.g, Blue: c.b } }
            })
        } }, i18nc("@action:undo", "Gradient"))
    }
    Office.SettingRow {
        visible: section.style === "GRADIENT"
        label: i18nc("@label:listbox a ready gradient", "Preset")
        Office.PopupField {
            text: Office.ObjectPresets.gradients.find(one => one.name === section.look.now.FillGradientName)?.text ?? i18nc("a gradient of one's own", "Custom")
            Accessible.name: i18nc("@label:listbox a ready gradient", "Preset")
            popup: Office.GalleryPopover {
                sections: [{ title: "", entries: Office.ObjectPresets.gradients.map(one => Object.assign({ id: one.name }, one)) }]
                current: section.look.now.FillGradientName ?? ""
                picture: Component { Office.GradientPicture { width: Kirigami.Units.gridUnit * 4; height: Kirigami.Units.gridUnit * 2.5; gradient: parent?.entry ?? null } }
                onPicked: (entry) => section.look.set({ FillGradientName: entry.name }, i18nc("@action:undo", "Gradient"))
            }
        }
    }
    Office.GradientStops {
        visible: section.style === "GRADIENT" && section.gradientStops.length > 1
        Layout.fillWidth: true
        stops: section.gradientStops
        onEdited: (stops) => section.setStops(stops)
        onDragged: (active) => section.look.dragging = active
    }
    Office.SettingRow {
        visible: section.style === "GRADIENT"
        label: i18nc("@label:listbox the form of a gradient", "Form")
        Choice {
            name: "FillGradient"
            part: "Style"
            title: i18nc("@action:undo", "Gradient")
            choices: [["LINEAR", i18nc("@item a form of gradient", "Linear")], ["AXIAL", i18nc("@item a form of gradient", "From the middle")], ["RADIAL", i18nc("@item a form of gradient", "Circle")],
                ["ELLIPTICAL", i18nc("@item a form of gradient", "Ellipse")], ["SQUARE", i18nc("@item a form of gradient", "Square")], ["RECT", i18nc("@item a form of gradient", "Rectangle")]]
        }
    }
    Office.SettingRow {
        visible: section.style === "GRADIENT" && section.gradient?.Style !== "RADIAL"
        label: i18nc("@label of a gradient", "Angle")
        Number { name: "FillGradient"; part: "Angle"; per: 10; unit: "°"; least: 0; most: 3600; title: i18nc("@action:undo", "Gradient Angle") }
    }
    Office.SettingRow {
        visible: section.style === "GRADIENT" && !["LINEAR", "AXIAL"].includes(section.gradient?.Style ?? "LINEAR")
        label: i18nc("@label of a gradient, from the left and from the top", "Center")
        Number { name: "FillGradient"; part: "XOffset"; unit: "%"; least: 0; most: 100; title: i18nc("@action:undo", "Gradient Center") }
        Number { name: "FillGradient"; part: "YOffset"; unit: "%"; least: 0; most: 100; title: i18nc("@action:undo", "Gradient Center") }
    }
    Office.SettingRow {
        visible: section.style === "GRADIENT"
        label: i18nc("@label how much of a gradient is all of its first color", "Edge")
        Number { name: "FillGradient"; part: "Border"; unit: "%"; least: 0; most: 100; title: i18nc("@action:undo", "Gradient Edge") }
    }

    // ---- pictures
    Office.SettingRow {
        visible: section.style === "BITMAP"
        label: i18nc("@label:listbox what a shape is filled with", "Picture")
        Office.PopupField {
            readonly property string stored: section.look.now.FillBitmapName ?? ""
            text: [...Office.ObjectPresets.textures, ...Office.ObjectPresets.patterns].find(one => one.name === stored)?.text ?? i18nc("a picture of one's own", "Your picture")
            Accessible.name: i18nc("@label:listbox what a shape is filled with", "Picture")
            popup: Office.GalleryPopover {
                id: textures
                current: section.look.now.FillBitmapName ?? ""
                tileWidth: Kirigami.Units.gridUnit * 4.5
                sections: [
                    { title: i18nc("@title:group pictures to fill with", "Textures"), entries: Office.ObjectPresets.textures.map(one => Object.assign({ id: one.name }, one)) },
                    { title: i18nc("@title:group pictures to fill with", "Patterns"), entries: Office.ObjectPresets.patterns.map(one => Object.assign({ id: one.name }, one)) }
                ]
                header: Component { Button { text: i18nc("@action:button", "Choose a File…"); icon.name: "document-open"; onClicked: { textures.close(); file.open() } } }
                picture: Component {
                    Image {
                        source: parent?.entry ? Office.ObjectPresets.picture(parent.entry.picture) : ""
                        width: Kirigami.Units.gridUnit * 2.8
                        height: width
                        fillMode: Image.PreserveAspectCrop
                    }
                }
                onPicked: (entry) => section.look.set({ FillBitmapName: entry.name }, i18nc("@action:undo", "Fill"))
            }
        }
    }
    Office.FileChooser {
        id: file
        title: i18nc("@title:window", "Fill with a Picture")
        nameFilters: [i18n("Pictures (%1)", "*.png *.jpg *.jpeg *.webp *.gif *.svg *.svgz *.bmp *.tif *.tiff"), i18n("All files (%1)", "*")]
        onPicked: (files) => section.look.ask("fillWith", { url: String(files[0]), title: i18nc("@action:undo", "Fill") })
    }
    Office.SettingRow {
        visible: section.style === "BITMAP"
        label: i18nc("@label:listbox how a picture fills a shape", "Laid")
        Choice {
            name: "FillBitmapMode"
            title: i18nc("@action:undo", "Fill")
            choices: [["REPEAT", i18nc("@item how a picture fills a shape", "Tiled")], ["STRETCH", i18nc("@item how a picture fills a shape", "Stretched")], ["NO_REPEAT", i18nc("@item how a picture fills a shape", "Once")]]
        }
    }
    readonly property bool sized: section.style === "BITMAP" && section.look.now.FillBitmapMode !== "STRETCH"
    Office.SettingRow {
        visible: section.sized
        label: i18nc("@label the size of a picture that fills a shape: its width, its height", "Size")
        Number { name: "FillBitmapSizeX"; length: true; least: 0; title: i18nc("@action:undo", "Width of the Picture") }
        Number { name: "FillBitmapSizeY"; length: true; least: 0; title: i18nc("@action:undo", "Height of the Picture") }
    }
    Office.SettingRow {
        visible: section.sized
        label: i18nc("@label:listbox where a picture that fills a shape starts from", "Start from")
        Choice {
            name: "FillBitmapRectanglePoint"
            title: i18nc("@action:undo", "Fill")
            choices: [["LEFT_TOP", i18nc("@item a place in a shape", "Top left")], ["MIDDLE_TOP", i18nc("@item a place in a shape", "Top")], ["RIGHT_TOP", i18nc("@item a place in a shape", "Top right")],
                ["LEFT_MIDDLE", i18nc("@item a place in a shape", "Left")], ["MIDDLE_MIDDLE", i18nc("@item a place in a shape", "Middle")], ["RIGHT_MIDDLE", i18nc("@item a place in a shape", "Right")],
                ["LEFT_BOTTOM", i18nc("@item a place in a shape", "Bottom left")], ["MIDDLE_BOTTOM", i18nc("@item a place in a shape", "Bottom")], ["RIGHT_BOTTOM", i18nc("@item a place in a shape", "Bottom right")]]
        }
    }
    Office.SettingRow {
        visible: section.style === "BITMAP" && section.look.now.FillBitmapMode === "REPEAT"
        label: i18nc("@label how far tiles are moved, across and down", "Moved")
        Number { name: "FillBitmapPositionOffsetX"; unit: "%"; least: 0; most: 100; title: i18nc("@action:undo", "Tiles Moved Across") }
        Number { name: "FillBitmapPositionOffsetY"; unit: "%"; least: 0; most: 100; title: i18nc("@action:undo", "Tiles Moved Down") }
    }

    // ---- lines
    Office.SettingRow {
        visible: section.style === "HATCH"
        label: i18nc("@label:listbox lines that fill a shape", "Lines")
        Choice {
            name: "FillHatch"
            part: "Style"
            title: i18nc("@action:undo", "Fill")
            choices: [["SINGLE", i18nc("@item lines that fill a shape", "One way")], ["DOUBLE", i18nc("@item lines that fill a shape", "Crossed")], ["TRIPLE", i18nc("@item lines that fill a shape", "Three ways")]]
        }
    }
    Office.SettingRow {
        visible: section.style === "HATCH"
        label: i18nc("@label", "Color")
        Tint { property: "FillHatch"; part: "Color"; title: i18nc("@action:undo", "Color of the Lines") }
    }
    Office.SettingRow {
        visible: section.style === "HATCH"
        label: i18nc("@label between lines that fill a shape, and how they are turned", "Spacing, angle")
        Number { name: "FillHatch"; part: "Distance"; length: true; least: 10; title: i18nc("@action:undo", "Spacing of the Lines") }
        Number { name: "FillHatch"; part: "Angle"; per: 10; unit: "°"; least: 0; most: 3600; title: i18nc("@action:undo", "Angle of the Lines") }
    }
    Office.ObjectSwitch { visible: section.style === "HATCH"; look: section.look; name: "FillBackground"; text: i18nc("@option:check behind lines that fill a shape", "Color behind") }
    Office.SettingRow {
        visible: section.style === "HATCH" && !!section.look.now.FillBackground
        label: i18nc("@label the color behind lines that fill a shape", "Behind")
        Tint { property: "FillColor"; command: "FillColor"; title: i18nc("@action:undo", "Fill Color") }
    }

    Office.SettingRow {
        visible: !["NONE", ""].includes(section.style)
        label: i18nc("@label", "Transparency")
        Number { name: "FillTransparence"; unit: "%"; least: 0; most: 100; title: i18nc("@action:undo", "Transparency") }
    }
}
