// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

// The chart selected: what it is and shows, by names of our own. LibreOffice leaves what is done to it out of the
// document's Undo, so each is a step here.

import { controller, hold, read, release, reselect, step } from "uno.mjs"

function chart() {
    const chosen = controller().Selection
    const one = !chosen ? null : "Count" in chosen && !("CLSID" in chosen) ? chosen.Count === 1 && chosen[0] : chosen
    return one && String(read(one, "CLSID", "")).toUpperCase() === "12DCAE26-281F-416F-A234-C3086127382E" ? one.Model : null
}

const types = { columns: { of: "Bar", Vertical: false }, bars: { of: "Bar", Vertical: true }, lines: { of: "Line", SymbolType: -3 }, areas: { of: "Area" }, pie: { of: "Pie" }, donut: { of: "Donut" }, points: { of: "XY", Lines: false }, net: { of: "Net" } }
const ofType = ["Vertical", "Stacked", "Percent", "Lines", "SymbolType"]
const diagramOf = model => model.Diagram.getDiagramType()
const create = kind => "com.sun.star.chart." + kind + "Diagram"
const round = type => type === "pie" || type === "donut"
function typeOf(model) {
    const kind = diagramOf(model).replace(/^.*\.|Diagram$/g, "")
    return Object.keys(types).find(name => types[name].of === kind && (kind !== "Bar" || types[name].Vertical === read(model.Diagram, "Vertical", false))) ?? kind.toLowerCase()
}
// Of a pie each slice has a color, of the rest each row of numbers: [{ name, color, look, back }], with the calls that bring it back.
function series(model) {
    const diagram = model.getFirstDiagram(), data = model.getData(), slices = round(typeOf(model))
    const all = diagram.getCoordinateSystems()[0].getChartTypes().reduce((all, type) => all.concat(type.getDataSeries()), [])
    const names = data.getColumnDescriptions().slice(-all.length)
    if (!slices) return all.map((one, i) => ({ name: names[i], color: one.Color, look: one, back: [one, "Color", [one.Color]] }))
    const first = all[0]
    return !first ? [] : data.getRowDescriptions().map((name, i) => {
        const look = first.getDataPointByIndex(i)
        // One without a color of its own says it has that of the row, and is drawn in the next of the chart's.
        return look.Color !== first.Color ? { name: name, color: look.Color, look: look, back: [look, "Color", [look.Color]] }
            : { name: name, color: diagram.getDefaultColorScheme().getColorByIndex(i), look: look, back: [first, "resetDataPoint", [i]] }
    })
}
function texts(model) {
    const diagram = model.Diagram
    return [model.HasLegend && model.Legend, read(diagram, "HasXAxis", false) && diagram.XAxis, read(diagram, "HasYAxis", false) && diagram.YAxis].filter(one => one && "CharHeight" in one)
}

// Of each: `read`, `set`, and the calls that bring it back to how it is now.
const parts = {
    Type: {
        read: typeOf,
        set(model, name) {
            const wanted = types[name], was = typeOf(model)
            model.createInstance(create(wanted.of))
            for (const one of ofType) if (one in wanted) model.Diagram[one] = wanted[one]
            // The share of the whole is of use in a pie, the number in the rest.
            const labels = read(model.Diagram, "DataCaption", 0)
            if (labels && round(was) !== round(name)) model.Diagram.DataCaption = round(name) ? 2 : 1
        },
        calls: model => [[model, "createInstance", [diagramOf(model)]], ...ofType.filter(name => name in model.Diagram).map(name => [model.Diagram, name, [model.Diagram[name]]]), ...parts.Labels.calls(model), ...parts.Colors.calls(model)],
    },
    Spread: {
        read: model => !("Stacked" in model.Diagram) ? undefined : model.Diagram.Percent ? "share" : model.Diagram.Stacked ? "stacked" : "side",
        set(model, wanted) {
            model.Diagram.Percent = wanted === "share"
            model.Diagram.Stacked = wanted !== "side"
        },
        calls: model => ["Percent", "Stacked"].map(name => [model.Diagram, name, [model.Diagram[name]]]),
    },
    Title: {
        read: model => (model.HasMainTitle ? model.Title.String : ""),
        set(model, text) {
            model.HasMainTitle = text !== ""
            if (text !== "") model.Title.String = text
        },
        calls: model => (model.HasMainTitle ? [[model, "HasMainTitle", [true]], [model.Title, "String", [model.Title.String]]] : [[model, "HasMainTitle", [false]]]),
    },
    Legend: {
        read: model => (model.HasLegend ? model.Legend.Alignment : "NONE"),
        set(model, where) {
            model.HasLegend = where !== "NONE"
            if (where !== "NONE") model.Legend.Alignment = where
        },
        calls: model => (model.HasLegend ? [[model, "HasLegend", [true]], [model.Legend, "Alignment", [model.Legend.Alignment]]] : [[model, "HasLegend", [false]]]),
    },
    Labels: {
        read: model => read(model.Diagram, "DataCaption", 0) & 3,
        set(model, what) { model.Diagram.DataCaption = what },
        calls: model => ("DataCaption" in model.Diagram ? [[model.Diagram, "DataCaption", [model.Diagram.DataCaption]]] : []),
    },
    Grid: {
        read: model => (round(typeOf(model)) ? undefined : read(model.Diagram, "HasYAxisGrid")),
        set(model, on) { model.Diagram.HasYAxisGrid = on },
        calls: model => [[model.Diagram, "HasYAxisGrid", [model.Diagram.HasYAxisGrid]]],
    },
    TextSize: {
        read: model => read(texts(model)[0], "CharHeight"),
        set(model, points) { for (const one of texts(model)) one.CharHeight = points },
        calls: model => texts(model).map(one => [one, "CharHeight", [one.CharHeight]]),
    },
    Colors: {
        read: model => series(model).map(one => ({ name: one.name, color: one.color })),
        set(model, { at, color }) { series(model)[at].look.Color = color },
        calls: model => series(model).map(one => one.back),
    },
    // { columns, rows, values }: a number that is not there is null.
    Data: {
        read(model) {
            const data = model.getData()
            return { columns: data.getColumnDescriptions(), rows: data.getRowDescriptions(), values: data.getData().map(row => row.map(value => (isNaN(value) || value < 1e-300 && value > 0 ? null : value))) }
        },
        set(model, { columns, rows, values }) {
            const data = model.getData()
            data.setData(values.map(row => row.map(value => value ?? NaN)))
            data.setColumnDescriptions(columns)
            data.setRowDescriptions(rows)
        },
        calls(model) {
            const data = model.getData()
            return [[data, "setData", [data.getData()]], [data, "setColumnDescriptions", [data.getColumnDescriptions()]], [data, "setRowDescriptions", [data.getRowDescriptions()]]]
        },
    },
}

// `Own`: its numbers are its own, not a sheet's.
export function look() {
    const model = chart()
    if (!model) return null
    const out = { count: 1, kind: "chart", Own: model.hasInternalDataProvider() }
    for (const name in parts) {
        const value = name === "Data" ? undefined : parts[name].read(model)
        if (value !== undefined) out[name] = value
    }
    return out
}
export function data() {
    const model = chart()
    return model && parts.Data.read(model)
}

let held = null
export function set({ values, title, live }) {
    const model = held?.model ?? chart()
    if (!model) return
    held = held ?? { model: hold(model), before: [], names: [] }
    held.title = title
    for (const name in values) {
        if (!held.names.includes(name)) {
            held.names.push(name)
            const before = parts[name].calls(model)
            before.forEach(call => hold(call[0]))
            held.before.push(...before)
        }
        parts[name].set(model, values[name])
    }
    if (!live) settle()
}
export function settle() {
    if (!held) return
    const { model, before, names, title } = held
    held = null
    const again = reselect()
    step(title, [...before, ...again], [...names.reduce((all, name) => all.concat(parts[name].calls(model)), []), ...again])
    before.forEach(call => release(call[0]))
    release(model)
}
