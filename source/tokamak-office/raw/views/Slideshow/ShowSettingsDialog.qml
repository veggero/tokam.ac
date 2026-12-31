// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import Office as Office

// How the slide show of this presentation goes. What is changed is so at once.
Kirigami.Dialog {
    id: dialog

    required property Item presenter
    readonly property var settings: dialog.presenter.settings
    readonly property var customNames: dialog.presenter.customShows.map(s => s.name)
    property var titles: []
    function set(values) { dialog.presenter.setSettings(values) }

    parent: Overlay.overlay
    title: i18nc("@title:window", "Slide Show Settings")
    preferredWidth: Kirigami.Units.gridUnit * 30
    padding: Kirigami.Units.largeSpacing * 1.5
    standardButtons: Kirigami.Dialog.Close
    onAboutToShow: dialog.presenter.document.call("show.titles", {}, titles => dialog.titles = titles)

    ColumnLayout {
        id: rows
        property real settingLabelColumnWidth: Kirigami.Units.gridUnit * 9
        spacing: Kirigami.Units.largeSpacing

        Office.SettingRow {
            label: i18n("Slides")
            Office.ChoiceControl {
                name: i18n("Slides")
                options: dialog.customNames.length ? [i18n("All"), i18n("From one on"), i18n("Custom show")] : [i18n("All"), i18n("From one on")]
                storedIndex: dialog.settings.all ? 0 : dialog.settings.custom ? 2 : 1
                onActivated: (index) => dialog.set(index === 0 ? { all: true, first: "", custom: "" } : index === 1 ? { all: false, custom: "", first: dialog.presenter.document.partNames[0] } : { all: false, first: "", custom: dialog.customNames[0] })
            }
        }
        Office.SettingRow {
            visible: !dialog.settings.all && !dialog.settings.custom
            label: i18n("First slide")
            Office.OptionsCombo {
                readonly property var names: dialog.presenter.document.partNames
                options: names.map((name, i) => i18nc("@item:inlistbox a slide's number and title", "%1. %2", i + 1, dialog.titles[i] || name))
                storedIndex: Math.max(0, names.indexOf(dialog.settings.first))
                onActivated: (index) => dialog.set({ first: names[index] })
            }
        }
        Office.SettingRow {
            visible: !dialog.settings.all && !!dialog.settings.custom
            label: i18n("Custom show")
            Office.OptionsCombo {
                options: dialog.customNames
                storedIndex: dialog.customNames.indexOf(dialog.settings.custom)
                onActivated: (index) => dialog.set({ custom: dialog.customNames[index] })
            }
        }
        Kirigami.Separator { Layout.fillWidth: true }
        Office.SettingRow {
            label: i18n("Shown")
            Office.ChoiceControl {
                name: i18n("Shown")
                options: [i18n("Full screen"), i18n("In a window")]
                storedIndex: dialog.settings.fullScreen === false ? 1 : 0
                onActivated: (index) => dialog.set({ fullScreen: index === 0 })
            }
        }
        Office.SettingRow {
            visible: dialog.settings.fullScreen !== false
            label: i18n("Screen")
            Office.OptionsCombo {
                readonly property var displays: dialog.presenter.displays
                options: displays.map(d => d.name)
                storedIndex: Math.max(0, displays.findIndex(d => d.display === (dialog.settings.display ?? 0)))
                onActivated: (index) => dialog.set({ display: displays[index].display })
            }
        }
        Office.SettingRow {
            label: i18n("Presenter console")
            Office.OptionsCombo {
                readonly property var modes: dialog.presenter.consoleModes
                options: modes.map(m => m.name)
                storedIndex: modes.findIndex(m => m.mode === dialog.presenter.consoleMode)
                onActivated: (index) => dialog.presenter.consoleMode = modes[index].mode
            }
        }
        Kirigami.Separator { Layout.fillWidth: true }
        Office.SettingRow {
            label: i18n("Next slide")
            Office.ChoiceControl {
                name: i18n("Next slide")
                options: [i18n("As each slide says"), i18n("Only on a click")]
                storedIndex: dialog.settings.manual ? 1 : 0
                onActivated: (index) => dialog.set({ manual: index === 1 })
            }
        }
        Office.SettingRow {
            label: i18n("At the end")
            Office.ChoiceControl {
                name: i18n("At the end")
                options: [i18n("Stop"), i18n("Start over")]
                storedIndex: dialog.settings.endless ? 1 : 0
                onActivated: (index) => dialog.set({ endless: index === 1 })
            }
        }
        Office.SettingRow {
            visible: !!dialog.settings.endless
            label: i18n("Pause before")
            Office.DraggableValueBox {
                Layout.preferredWidth: Kirigami.Units.gridUnit * 6
                from: 0
                to: 600
                value: dialog.settings.pause ?? 0
                format: ({ unit: i18nc("@item:valuesuffix seconds", "s"), integer: true })
                onValueEdited: (value) => dialog.set({ pause: Math.round(value) })
            }
            Item { Layout.fillWidth: true }
        }
        Kirigami.Separator { Layout.fillWidth: true }
        Office.SwitchSetting { text: i18n("A click anywhere goes on to the next slide"); on: dialog.settings.clickChanges !== false; onAsked: (wanted) => dialog.set({ clickChanges: wanted }) }
        Office.SwitchSetting { text: i18n("Show the pointer"); on: dialog.settings.pointer !== false; onAsked: (wanted) => dialog.set({ pointer: wanted }) }
        Office.SwitchSetting { text: i18n("Start with the pen"); on: !!dialog.settings.pen; onAsked: (wanted) => dialog.set({ pen: wanted }) }
        Office.SwitchSetting { text: i18n("Move animated pictures"); on: dialog.settings.animations !== false; onAsked: (wanted) => dialog.set({ animations: wanted }) }
        Office.SwitchSetting { text: i18n("Keep above other windows"); on: !!dialog.settings.onTop; onAsked: (wanted) => dialog.set({ onTop: wanted }) }
    }
}
