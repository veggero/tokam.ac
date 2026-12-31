// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import { service, struct, typed, controller } from "uno.mjs"

function settingsAt(path) {
    return service("com.sun.star.configuration.ConfigurationProvider")
        .createInstanceWithArguments("com.sun.star.configuration.ConfigurationUpdateAccess", typed("[]any", [struct("beans.PropertyValue", { Name: "nodepath", Value: path })]))
}
const from = {
    string: value => value,
    boolean: value => value === "true",
    short: value => Number(value),
    int: value => Number(value),
}

// Sets LibreOffice's own settings, and the keys of commands.
export function apply({ values, keys }) {
    set(values)
    setKeys(keys)
}
// Of { path, name, value, type }, as its registry writes them.
export function set(values) {
    const paths = new Map()
    for (const value of values) paths.set(value.path, (paths.get(value.path) ?? []).concat(value))
    for (const [path, list] of paths) {
        const node = settingsAt(path)
        let changed = false
        for (const { name, value, type } of list) {
            const wanted = from[type](value)
            if (node.getByName(name) === wanted) continue
            // A number is an "any" of the type it has in the registry, or is not taken.
            node.replaceByName(name, type === "short" ? typed("short", wanted) : wanted)
            changed = true
        }
        if (changed) node.commitChanges()
    }
}

// Each command's keys as they were before the first change to them here, to be put back.
let undone = []
function setKeys(changes) {
    const modules = service("com.sun.star.ui.ModuleUIConfigurationManagerSupplier")
    const module = service("com.sun.star.frame.ModuleManager").identify(controller().Frame)
    const own = modules.getUIConfigurationManager(module).getShortCutManager()
    const event = code => struct("awt.KeyEvent", code)
    const commandOf = code => { try { return own.getCommandByKeyEvent(event(code)) } catch (e) { return "" } }
    const put = (code, command) => command === "" ? own.removeKeyEvent(event(code)) : own.setKeyEvent(event(code), command)
    for (const { code, command } of undone.reverse()) try { put(code, command) } catch (e) {}
    undone = []
    const change = (code, command) => {
        const before = commandOf(code)
        if (before === command) return
        undone.push({ code, command: before })
        put(code, command)
    }
    // A key everything in LibreOffice has is taken off by giving it a command that does nothing here.
    for (const { gone } of changes) for (const code of gone) change(code, commandOf(code) === "" ? ".uno:None" : "")
    for (const { command, keys } of changes) for (const code of keys) change(code, command)
}

// How each of `names`, commands (".uno:Bold"), is where the caret is: "enabled", "disabled", or "unknown" for one nothing in this kind of document takes.
export function commandStates({ names }) {
    const frame = controller().Frame
    return names.map(name => bridge.stateOf(frame.__id, name))
}
