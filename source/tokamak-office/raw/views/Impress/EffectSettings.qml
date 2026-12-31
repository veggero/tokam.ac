// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Office as Office

// Everything about the picked effects.
ColumnLayout {
    id: root

    required property var animations
    readonly property var first: root.animations.first ?? ({})
    readonly property var known: root.animations.library.effects[root.shared("effect")] ?? null
    spacing: 0
    function shared(name) { return root.animations.pickedEffects.length ? root.animations.shared(name) : null }
    function set(values, title, plays) { root.animations.set(values, title, plays) }
    readonly property string mixedText: i18nc("@info several values that differ", "Mixed")

    Office.PanelSection {
        title: i18nc("@title:group an animation effect", "Effect")
        name: "effect"

        Office.SettingRow {
            label: i18nc("@label:listbox an animation", "Effect")
            Office.PopupField {
                text: root.shared("effect") === null ? root.mixedText : root.animations.titleOf(root.first)
                popup: Office.EffectChooser { animations: root.animations; columns: 4 }
            }
        }
        Office.SettingRow {
            visible: (root.known?.variants.length ?? 0) > 1
            label: i18nc("@label:listbox which way an effect goes", "Direction")
            Office.PopupField {
                text: root.shared("variant") === null ? root.mixedText : root.animations.variantOf(root.first)
                popup: Office.VariantChooser { animations: root.animations }
            }
        }
        Office.EffectOption {
            visible: !!root.shared("option")
            option: root.shared("option")
            onPicked: (value, plays) => root.set({ option: value }, i18nc("@action:undo", "Change Effect"), plays)
        }
        Office.SettingRow {
            label: i18nc("@label:listbox what is heard with an effect", "Sound")
            Office.PopupField {
                text: root.shared("sound") === null ? root.mixedText : Office.SoundNames.of(root.first.sound, root.animations.library.sounds)
                popup: Office.SoundPopover {
                    sounds: root.animations.library.sounds
                    sound: root.shared("sound")
                    onPicked: (sound) => root.set({ sound: sound }, i18nc("@action:undo", "Effect Sound"))
                }
            }
        }
        Office.SettingRow {
            id: ending
            visible: root.first.class !== "exit" && root.first.class !== "media"
            label: i18nc("@label:listbox what becomes of an object when its effect has ended", "Afterwards")
            readonly property var after: root.shared("after")
            Office.OptionsCombo {
                readonly property var ways: ["", "dim", "hide", "hideNext"]
                options: [i18nc("what becomes of an object after its effect", "Stays"), i18nc("what becomes of an object after its effect", "Dims to a color"), i18nc("what becomes of an object after its effect", "Hides"), i18nc("what becomes of an object after its effect", "Hides with the next effect")]
                storedIndex: ending.after ? ways.indexOf(ending.after.does) : -1
                detail: root.mixedText
                onActivated: (index) => root.set({ after: ways[index] === "dim" ? { does: "dim", color: 0x999999 } : { does: ways[index] } }, i18nc("@action:undo", "After the Effect"))
            }
        }
        Office.SettingRow {
            visible: ending.visible && ending.after?.does === "dim"
            label: i18nc("@label the color an object gets", "Color")
            Office.ColorBox {
                Layout.fillWidth: true
                color: ending.after?.color ?? 0
                onPicked: (color) => root.set({ after: { does: "dim", color: color } }, i18nc("@action:undo", "After the Effect"))
            }
        }
    }

    Office.PanelSection {
        title: i18nc("@title:group of an animation effect", "Timing")
        name: "effectTiming"

        Office.SettingRow {
            label: i18nc("@label:listbox when an effect starts", "Start")
            Office.OptionsCombo {
                readonly property var starts: [...root.animations.triggers.map(one => ({ trigger: one.id, text: one.text })),
                                               ...root.animations.objects.map(object => ({ trigger: "click", object: object.shape, text: i18nc("@item when an effect starts, %1 is an object", "On Click of “%1”", root.animations.objectName(object)) }))]
                readonly property var object: root.shared("object")
                options: starts.map(one => one.text)
                storedIndex: root.shared("trigger") === null || new Set(root.animations.pickedEffects.map(effect => effect.sequence)).size > 1 ? -1 : starts.findIndex(one => object ? one.object === object.shape : one.trigger === root.first.trigger)
                detail: root.mixedText
                onActivated: (index) => root.animations.start(starts[index].trigger, starts[index].object)
            }
        }
        Office.SettingRow {
            label: i18nc("@label how long an effect waits", "Delay")
            Office.SecondsBox {
                Layout.fillWidth: true
                stored: root.shared("delay")
                onSettled: (value) => root.set({ delay: value }, i18nc("@action:undo", "Effect Delay"))
            }
        }
        Office.SettingRow {
            visible: root.first.duration > 0.002
            label: i18nc("@label how long an effect takes", "Duration")
            Office.SecondsBox {
                Layout.fillWidth: true
                from: 0.01
                stored: root.shared("duration")
                onSettled: (value) => root.set({ duration: value }, i18nc("@action:undo", "Effect Duration"), true)
            }
        }
        Office.SettingRow {
            visible: root.first.duration > 0.002
            label: i18nc("@label:listbox how many times an effect plays", "Repeat")
            Office.OptionsCombo {
                readonly property var usual: [1, 2, 3, 4, 5, 10]
                readonly property var stored: root.shared("repeat")
                readonly property var times: [...usual, ...typeof stored === "number" && !usual.includes(stored) ? [stored] : [], "click", "slide"]
                options: times.map(one => one === 1 ? i18nc("an effect plays", "Once") : one === "click" ? i18nc("an effect plays", "Until the next click") : one === "slide" ? i18nc("an effect plays", "Until the slide ends") : i18np("%1 time", "%1 times", one))
                storedIndex: times.indexOf(stored)
                detail: root.mixedText
                onActivated: (index) => root.set({ repeat: times[index] }, i18nc("@action:undo", "Repeat Effect"))
            }
        }
        Office.SwitchSetting {
            visible: root.known?.reverses ?? false
            text: i18n("And back again")
            on: root.first.reverse ?? false
            onAsked: (wanted) => root.set({ reverse: wanted }, i18nc("@action:undo", "Effect Timing"), true)
        }
        Office.SwitchSetting {
            visible: root.known?.smooth || root.first.class === "path"
            text: i18n("Starts slowly")
            on: root.first.smoothStart ?? false
            onAsked: (wanted) => root.set({ smoothStart: wanted }, i18nc("@action:undo", "Effect Timing"), true)
        }
        Office.SwitchSetting {
            visible: root.known?.smooth || root.first.class === "path"
            text: i18n("Ends slowly")
            on: root.first.smoothEnd ?? false
            onAsked: (wanted) => root.set({ smoothEnd: wanted }, i18nc("@action:undo", "Effect Timing"), true)
        }
        Office.SwitchSetting {
            visible: root.first.class !== "media"
            text: i18n("Goes back to the start when done")
            on: root.first.rewind ?? false
            onAsked: (wanted) => root.set({ rewind: wanted }, i18nc("@action:undo", "Effect Timing"))
        }
    }

    Office.PanelSection {
        id: words
        visible: root.first.lines > 0 && root.first.class !== "media"
        title: i18nc("@title:group of an animation effect", "Text")
        name: "effectText"
        readonly property var group: root.first.group ?? ({ level: -1 })
        readonly property bool parted: words.group.level > 0

        Office.SettingRow {
            label: i18nc("@label:listbox how the paragraphs of a text come", "Paragraphs")
            Office.OptionsCombo {
                options: [i18nc("how the paragraphs of a text come", "As one object"), i18nc("how the paragraphs of a text come", "All at once"),
                          ...Array.from({ length: root.first.depth ?? 0 }, (_, i) => i ? i18nc("how the paragraphs of a text come", "One by one down to level %1", i + 1) : i18nc("how the paragraphs of a text come", "One by one"))]
                storedIndex: words.group.level + 1
                onActivated: (index) => root.set({ group: { level: index - 1 } }, i18nc("@action:undo", "Text Animation"), true)
            }
        }
        Office.SettingRow {
            visible: words.parted
            label: i18nc("@label when the next paragraph comes", "Next one")
            Office.JoinedButtons {
                fill: true
                Layout.fillWidth: true
                implicitHeight: Office.SettingStyle.fieldHeight
                model: [{ text: i18nc("the next paragraph comes", "On Click") }, { text: i18nc("the next paragraph comes", "After") }]
                currentIndex: words.group.auto < 0 ? 0 : 1
                onActivated: (index) => { if (index !== currentIndex) root.set({ group: { auto: index ? 0 : -1 } }, i18nc("@action:undo", "Text Animation")) }
            }
            Office.SecondsBox {
                visible: words.group.auto >= 0
                Layout.preferredWidth: Office.SettingStyle.fieldHeight * 2
                stored: Math.max(0, words.group.auto ?? 0)
                onSettled: (value) => root.set({ group: { auto: value } }, i18nc("@action:undo", "Text Animation"))
            }
        }
        Office.SwitchSetting {
            visible: words.parted
            text: i18n("From the last to the first")
            on: words.group.reverse ?? false
            onAsked: (wanted) => root.set({ group: { reverse: wanted } }, i18nc("@action:undo", "Text Animation"), true)
        }
        Office.SwitchSetting {
            visible: words.group.level >= 0 && (root.first.framed ?? false)
            text: i18n("The shape comes too")
            on: words.group.form ?? false
            onAsked: (wanted) => root.set({ group: { form: wanted } }, i18nc("@action:undo", "Text Animation"), true)
        }
        Office.SettingRow {
            label: i18nc("@label:listbox how the letters of a text come", "Letters")
            Office.OptionsCombo {
                options: [i18nc("how the letters of a text come", "All at once"), i18nc("how the letters of a text come", "Word by word"), i18nc("how the letters of a text come", "Letter by letter")]
                storedIndex: root.shared("iterate") ?? -1
                detail: root.mixedText
                onActivated: (index) => root.set({ iterate: index }, i18nc("@action:undo", "Text Animation"), true)
            }
        }
        Office.SettingRow {
            visible: root.first.iterate > 0
            label: i18nc("@label how long after a word or a letter the next one comes, in parts of the duration", "Between")
            Office.SettledValueBox {
                Layout.fillWidth: true
                from: 0
                to: NaN
                format: ({ unit: "%", scale: 100, step: 0.01 })
                stored: root.shared("interval")
                onSettled: (value) => root.set({ interval: value }, i18nc("@action:undo", "Text Animation"), true)
            }
        }
    }
}
