// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

// The lines around and between the selected cells, of a sheet or of a table in a text. A line is { style, width, color },
// style as in com.sun.star.table.BorderLineStyle and width in 1/100 mm; null is none.

import { controller, dispatch, document, read, struct, supports, typed, undoable } from "uno.mjs"

const sides = { top: "TopLine", bottom: "BottomLine", left: "LeftLine", right: "RightLine", across: "HorizontalLine", down: "VerticalLine" }
const diagonals = { falling: "DiagonalTLBR2", rising: "DiagonalBLTR2" }

function selected() {
    const selection = document().CurrentSelection
    if (supports(selection, "sheet.SheetCellRange") || supports(selection, "sheet.SheetCellRanges")) return selection
    const cursor = read(controller(), "ViewCursor", null), table = cursor && read(cursor, "TextTable", null)
    if (!table) return null
    return table.getCellRangeByName(supports(selection, "text.TextTableCursor") ? selection.getRangeName() : cursor.Cell.CellName)
}
function lineOf(line) { return line.LineWidth || line.OuterLineWidth ? { style: line.LineStyle, width: line.LineWidth || line.OuterLineWidth, color: "#" + (line.Color & 0xffffff).toString(16).padStart(6, "0") } : null }

// Of each side its line; none of those that differ.
export function borders() {
    const cells = selected()
    if (!cells) return null
    const border = cells.TableBorder2, answer = { diagonals: "DiagonalTLBR2" in cells }
    for (const side in sides) if (border[`Is${sides[side]}Valid`]) answer[side] = lineOf(border[sides[side]])
    if (answer.diagonals) for (const side in diagonals) answer[side] = lineOf(cells[diagonals[side]])
    return answer
}
function made(line, scale) {
    return struct("table.BorderLine2", line ? { Color: parseInt(line.color.slice(1), 16), LineStyle: line.style, LineWidth: Math.round(line.width * scale), OuterLineWidth: Math.round(line.width * scale) } : {})
}
function drawInText(cells, lines, line) {
    const border = {}
    for (const side in sides) {
        border[`Is${sides[side]}Valid`] = lines.includes(side)
        if (lines.includes(side)) border[sides[side]] = made(line, 1)
    }
    cells.TableBorder2 = struct("table.TableBorder2", border)
}
// Undo does not bring back what TableBorder2 of cells of a sheet had before. This command takes twips.
function drawOnSheet(cells, lines, line) {
    const of = side => made(lines.includes(side) ? line : null, 1440 / 2540)
    const valid = Object.keys(sides).reduce((bits, side, i) => bits | (lines.includes(side) ? 1 << i : 0), 0)
    dispatch("SetBorderStyle", { OuterBorder: [of("left"), of("right"), of("bottom"), of("top"), 0, 0, 0, 0, 0],
        InnerBorder: [of("across"), of("down"), typed("short", 0), typed("short", valid), 0] })
}
// `lines` are the names of the sides to change.
export function setBorders({ lines, line, title }) {
    const cells = selected()
    undoable(title, () => {
        if (lines.some(side => side in sides)) (supports(cells, "text.CellRange") ? drawInText : drawOnSheet)(cells, lines, line)
        if ("DiagonalTLBR2" in cells) for (const side of lines) if (side in diagonals) cells[diagonals[side]] = made(line, 1)
    })
}
