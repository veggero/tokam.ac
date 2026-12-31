// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import Office as Office

// The scenarios of a sheet: which of them its cells show, and new ones of the selected cells.
Office.CommandMenuButton {
    id: button

    readonly property Office.OfficeDocument document: Office.Editing.document
    readonly property var scenarios: query.value?.scenarios ?? []
    readonly property string shown: scenarios.find(s => s.shown)?.name ?? ""

    command: "ScenarioManager"
    iconName: "view-choose"
    labelled: true
    label: i18n("Scenarios")
    tip: i18n("Different values for the same cells")
    popup: Menu {
        id: menu
        // A Repeater's entries would not stay first as they come and go.
        Instantiator {
            model: button.scenarios
            onObjectAdded: (at, entry) => menu.insertItem(at, entry)
            onObjectRemoved: (at, entry) => menu.removeItem(entry)
            Office.CheckEntry {
                required property var modelData
                text: modelData.name.replace(/&/g, "&&")
                on: modelData.shown
                onTriggered: button.change("show", { name: modelData.name, title: i18n("Show Scenario") })
            }
        }
        MenuSeparator { visible: button.scenarios.length > 0; height: visible ? implicitHeight : 0 }
        Office.MenuEntry { text: i18n("New from the Selected Cells…"); icon.name: "list-add"; enabled: query.value?.ready ?? false; onTriggered: naming.load().open() }
        Office.MenuEntry { text: i18nc("@action:inmenu %1 is a scenario", "Delete “%1”", button.shown); icon.name: "edit-delete"; visible: button.shown !== ""; onTriggered: button.change("remove", { name: button.shown, title: i18n("Delete Scenario") }) }
    }

    function change(what, values) { button.document.call("scenarios." + what, values, () => query.refresh()) }

    Office.OfficeQuery { id: query; document: button.document; script: "scenarios.list" }
    Office.DialogLoader {
        id: naming
        host: button
        sourceComponent: Office.SaveNameDialog {
            title: i18nc("@title:window", "New Scenario")
            replaces: false
            replacesText: i18n("There is already a sheet or scenario of this name")
            store: QtObject {
                function nameFor(name) { return /[\\/?*\[\]:]/.test(name) ? "" : name.trim() }
                function contains(name) { return (query.value?.taken ?? []).includes(nameFor(name)) }
            }
            onAboutToShow: {
                let n = button.scenarios.length + 1
                while (store.contains(i18nc("the name of a scenario", "Scenario %1", n))) ++n
                name = i18nc("the name of a scenario", "Scenario %1", n)
            }
            onChosen: (name) => button.change("add", { name, title: i18n("New Scenario") })
        }
    }
}
