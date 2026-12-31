// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Shapes
import org.kde.kirigami as Kirigami
import Office as Office

// Over the slide while what moves on it is edited: beside each object the clicks it moves on, and the ways
// the ones along a path go, the picked one's with its points to drag.
Item {
    id: root

    required property Item view
    required property var animations

    // Where the slide is, and an object's rectangle on it.
    readonly property rect slide: {
        // Both follow every scroll and zoom.
        root.view.pages; root.view.zoom
        return root.view.toView(Qt.rect(0, 0, Math.round(root.animations.size[0] / 2540 * 1440), Math.round(root.animations.size[1] / 2540 * 1440)))
    }
    function placeOf(shape) {
        const rect = root.animations.objects[shape]?.rect ?? [0, 0, 0, 0], x = root.slide.width / root.animations.size[0], y = root.slide.height / root.animations.size[1]
        return Qt.rect(rect[0] * x, rect[1] * y, rect[2] * x, rect[3] * y)
    }

    // One for each click an object moves on: { shape, text, place: how many are above it, ids }.
    readonly property var marks: {
        const marks = []
        for (const effect of root.animations.effects) {
            const text = effect.object ? "" : String(effect.click)
            const same = marks.filter(mark => mark.shape === effect.shape), known = same.find(mark => mark.text === text)
            if (known) known.ids.push(effect.id)
            else marks.push({ shape: effect.shape, text: text, place: same.length, ids: [effect.id] })
        }
        return marks
    }

    Item {
        id: sheet
        x: root.slide.x
        y: root.slide.y
        width: root.slide.width
        height: root.slide.height

        Repeater {
            model: root.animations.effects.filter(effect => effect.path !== "" && effect.shape >= 0).map(effect => effect.id)
            Office.MotionPath {
                required property int modelData
                readonly property var effect: root.animations.effects[modelData] ?? null
                readonly property rect object: root.placeOf(effect?.shape ?? -1)
                anchors.fill: parent
                path: effect?.path ?? ""
                from: Qt.rect(object.x, object.y, object.width, object.height)
                picked: root.animations.picked.includes(modelData)
                editable: picked && root.animations.picked.length === 1
                onAsked: (modifiers) => root.animations.pick(modifiers & Qt.ControlModifier ? [...root.animations.picked, modelData] : [modelData])
                onChanged: (path) => root.animations.set({ path: path }, i18nc("@action:undo", "Change Path"), true)
            }
        }

        Repeater {
            model: root.marks
            AbstractButton {
                id: mark
                required property var modelData
                readonly property rect object: root.placeOf(modelData.shape)
                readonly property bool picked: modelData.ids.some(id => root.animations.picked.includes(id))
                visible: modelData.shape >= 0
                implicitWidth: Math.max(implicitHeight, number.implicitWidth + Kirigami.Units.smallSpacing * 2)
                implicitHeight: Math.round(Kirigami.Units.gridUnit * 1.1)
                // Left of the object, or on its edge where there is no room.
                x: Math.round(Math.max(object.x - width - Kirigami.Units.smallSpacing, 2 - Math.max(0, root.slide.x)))
                y: Math.round(object.y + modelData.place * (height + 2))
                z: 1
                hoverEnabled: true
                focusPolicy: Qt.NoFocus
                text: modelData.text ? i18n("Moves on click %1", modelData.text) : i18n("Moves on a click on an object")
                ToolTip.text: modelData.ids.map(id => root.animations.effects[id]).filter(effect => effect).map(effect => root.animations.titleOf(effect)).filter((title, i, all) => all.indexOf(title) === i).join(", ")
                ToolTip.visible: hovered
                ToolTip.delay: Kirigami.Units.toolTipDelay
                onPressed: {
                    const more = Office.ModifierWatcher.modifiers & Qt.ControlModifier ? root.animations.picked.filter(id => !modelData.ids.includes(id)) : []
                    root.animations.pick([...more, ...modelData.ids])
                }
                background: Rectangle {
                    Kirigami.Theme.colorSet: Kirigami.Theme.View
                    Kirigami.Theme.inherit: false
                    radius: Kirigami.Units.cornerRadius - 2
                    color: mark.picked ? Kirigami.Theme.highlightColor : Kirigami.Theme.backgroundColor
                    border.color: mark.picked || mark.hovered ? Kirigami.Theme.highlightColor : Kirigami.ColorUtils.linearInterpolation(Kirigami.Theme.backgroundColor, Kirigami.Theme.textColor, 0.45)
                }
                contentItem: Item {
                    Label {
                        id: number
                        visible: mark.modelData.text !== ""
                        anchors.centerIn: parent
                        text: mark.modelData.text
                        font: Kirigami.Theme.smallFont
                        color: mark.picked ? Kirigami.Theme.highlightedTextColor : Kirigami.Theme.textColor
                    }
                    Kirigami.Icon {
                        visible: !number.visible
                        anchors.centerIn: parent
                        width: Kirigami.Units.iconSizes.small
                        height: width
                        source: "input-mouse-click-left"
                        color: number.color
                    }
                }
            }
        }
    }

    Loader {
        active: root.animations.drawing !== ""
        anchors.fill: parent
        sourceComponent: Office.PathDrawing {
            slide: root.slide
            object: root.placeOf(root.animations.drawing === "replace" ? root.animations.first?.shape ?? -1 : root.animations.held[0] ?? -1)
            onDone: (path) => root.animations.drawn(path)
            onCancelled: root.animations.drawing = ""
        }
        onLoaded: item.forceActiveFocus()
    }
}
