// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import Office as Office

// The line of the objects selected, and what it ends with.
Office.PanelSection {
    id: section

    required property Office.ObjectLook look
    readonly property var now: section.look.now
    readonly property bool drawn: !["NONE", undefined].includes(section.now.LineStyle)
    // Only a line that is open has ends.
    readonly property bool open: section.look.parts.length > 0 && section.look.parts.every(kind => ["line", "connector", "measure"].includes(kind))
    title: i18nc("@title:group the outline of a shape", "Line")
    name: "object.line"

    component Number: Office.ObjectNumber { look: section.look }
    component Choice: Office.ObjectChoice { look: section.look }

    // LibreOffice numbers the ones it knows already: "Dash 2".
    function presetOf(list, name) { return list.find(one => one.name === name) ?? list.find(one => one.name === (name ?? "").replace(/ \d+$/, "")) ?? null }

    Office.SettingRow {
        label: i18nc("@label:listbox of a line: solid, dashed…", "Style")
        Office.PopupField {
            id: style
            readonly property var dash: section.now.LineStyle === "DASH" ? section.presetOf(Office.ObjectPresets.dashes, section.now.LineDashName) : null
            readonly property var plain: ({ NONE: i18nc("@item no line", "None"), SOLID: i18nc("@item a line without gaps", "Solid"), DASH: style.dash?.text ?? i18nc("@item a line with gaps of one's own", "Dashed") })
            text: section.now.LineStyle === null ? i18nc("@info several values that differ", "Mixed") : style.plain[section.now.LineStyle] ?? ""
            Accessible.name: i18nc("@label:listbox of a line: solid, dashed…", "Style")
            popup: Office.GalleryPopover {
                columns: 2
                tileWidth: Kirigami.Units.gridUnit * 7.5
                current: section.now.LineStyle === "DASH" ? style.dash?.name ?? "" : section.now.LineStyle ?? ""
                sections: [{ title: "", entries: [{ id: "NONE", text: style.plain.NONE }, { id: "SOLID", text: style.plain.SOLID }, ...Office.ObjectPresets.dashes.map(one => Object.assign({ id: one.name }, one))] }]
                picture: Component { Office.LinePicture { width: Kirigami.Units.gridUnit * 6; dash: parent?.entry.dash ? parent.entry : null; opacity: parent?.entry.id === "NONE" ? 0 : 1 } }
                onPicked: (entry) => section.look.set(entry.dash ? { LineDashName: entry.name, LineStyle: "DASH" } : { LineStyle: entry.id }, i18nc("@action:undo", "Line Style"))
            }
        }
    }
    Office.SettingRow {
        visible: section.drawn
        label: i18nc("@label of a line", "Color, width")
        Office.ObjectColor { look: section.look; property: "LineColor"; command: "XLineColor"; title: i18nc("@action:undo", "Line Color") }
        // The thickness of a line is spoken of in points everywhere.
        Number { name: "LineWidth"; per: 2540 / 72; unit: "pt"; decimals: 1; step: 0.25; least: 0; title: i18nc("@action:undo", "Line Width") }
    }
    Office.SettingRow {
        visible: section.drawn
        label: i18nc("@label", "Transparency")
        Number { name: "LineTransparence"; unit: "%"; least: 0; most: 100; title: i18nc("@action:undo", "Line Transparency") }
    }
    Office.SettingRow {
        visible: section.drawn && !section.open
        label: i18nc("@label:listbox of a line", "Corners")
        Choice {
            name: "LineJoint"
            title: i18nc("@action:undo", "Corners of the Line")
            choices: [["ROUND", i18nc("@item the corners of a line", "Round")], ["MITER", i18nc("@item the corners of a line", "Sharp")], ["BEVEL", i18nc("@item the corners of a line", "Cut")], ["NONE", i18nc("@item the corners of a line", "Open")]]
        }
    }
    Office.SettingRow {
        visible: section.drawn && (section.open || section.now.LineStyle === "DASH")
        label: i18nc("@label:listbox how a line, or its dashes, end", "Caps")
        Choice {
            name: "LineCap"
            title: i18nc("@action:undo", "Caps of the Line")
            choices: [["BUTT", i18nc("@item how a line ends", "Flat")], ["ROUND", i18nc("@item how a line ends", "Round")], ["SQUARE", i18nc("@item how a line ends", "Square")]]
        }
    }
    Office.SettingRow {
        visible: section.now.EdgeKind !== undefined
        label: i18nc("@label:listbox how a connector goes from one shape to the other", "Route")
        Choice {
            name: "EdgeKind"
            title: i18nc("@action:undo", "Connector")
            choices: [["STANDARD", i18nc("@item how a connector goes", "Right angles")], ["LINES", i18nc("@item how a connector goes", "Bent at the ends")], ["LINE", i18nc("@item how a connector goes", "Straight")], ["CURVE", i18nc("@item how a connector goes", "Curved")]]
        }
    }

    component End: Office.PopupField {
        id: ending
        // "Start" or "End".
        required property string side
        readonly property string title: ending.side === "Start" ? i18nc("@info:tooltip what a line has at its start", "Start") : i18nc("@info:tooltip what a line has at its end", "End")
        readonly property var stored: section.now["Line" + ending.side + "Name"]
        readonly property var preset: section.presetOf(Office.ObjectPresets.ends, ending.stored)
        text: ending.stored === null ? i18nc("@info several values that differ", "Mixed") : !ending.stored ? i18nc("@item nothing at the end of a line", "None") : ending.preset?.text ?? i18nc("an end of a line of one's own", "Custom")
        Accessible.name: ending.title
        popup: Office.GalleryPopover {
            tileWidth: Kirigami.Units.gridUnit * 4.6
            columns: 4
            current: ending.preset?.name ?? (ending.stored === "" ? "none" : "")
            sections: [{ title: "", entries: [{ id: "none", text: i18nc("@item nothing at the end of a line", "None") }, ...Office.ObjectPresets.ends.map(one => Object.assign({ id: one.name }, one))] }]
            picture: Component {
                Office.LinePicture {
                    width: Kirigami.Units.gridUnit * 3.4
                    end: parent?.entry.path ? parent.entry : null
                    transform: Scale { origin.x: width / 2; xScale: ending.side === "Start" ? -1 : 1 }
                }
            }
            onPicked: (entry) => {
                const values = {}
                values["Line" + ending.side + "Name"] = entry.name ?? ""
                // One that never had any would be too small to see on a thick line.
                if (entry.name && !ending.stored) values["Line" + ending.side + "Width"] = Math.max(300, (section.now.LineWidth ?? 0) * 3)
                if (entry.name) values["Line" + ending.side + "Center"] = /^(Circle|Square|Diamond)/.test(entry.name)
                section.look.set(values, ending.title)
            }
        }
    }
    Office.SettingRow {
        visible: section.open && section.drawn
        label: i18nc("@label:listbox what a line has at its start", "Start")
        End { side: "Start"; Layout.preferredWidth: 1 }
        Number { visible: !!section.now.LineStartName; Layout.preferredWidth: 1; name: "LineStartWidth"; length: true; least: 0; title: i18nc("@action:undo", "Size of the Start of the Line") }
    }
    Office.SettingRow {
        visible: section.open && section.drawn
        label: i18nc("@label:listbox what a line has at its end", "End")
        End { side: "End"; Layout.preferredWidth: 1 }
        Number { visible: !!section.now.LineEndName; Layout.preferredWidth: 1; name: "LineEndWidth"; length: true; least: 0; title: i18nc("@action:undo", "Size of the End of the Line") }
    }
}
