// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import org.kde.kirigami as Kirigami
import Office as Office

// The first choices of a gallery in a row of commands, each a small picture and its name, as many as
// there is `room` for, and an arrow that opens all of them:
//   CommandGallery { choices: [{ id, text }]; current; picture: Component; popup: Office.GalleryPopover {…}; onPicked: (entry) => … }
Item {
    id: gallery

    property var choices: []
    property string current: ""
    property Component picture
    property real pictureWidth: Kirigami.Units.gridUnit * 2.4
    property real room: Kirigami.Units.gridUnit * 30
    // What the arrow is called.
    property string moreText
    property Component popup
    signal picked(var entry)

    readonly property real gap: Math.round(Kirigami.Units.smallSpacing / 2)
    readonly property real beside: gallery.pictureWidth + Kirigami.Units.smallSpacing * 4
    FontMetrics { id: metrics; font: Kirigami.Theme.defaultFont }
    function widthOf(entry) { return Math.ceil(metrics.advanceWidth(entry.text)) + 2 + gallery.beside }
    readonly property var shownChoices: {
        let left = gallery.room - more.width
        const fit = []
        for (const entry of gallery.choices) {
            left -= gallery.widthOf(entry) + gallery.gap
            if (left < 0 && fit.length > 1) break
            fit.push(entry)
        }
        // The one in use is among them.
        const now = gallery.choices.find(entry => entry.id === gallery.current)
        if (now && !fit.includes(now)) {
            let room = gallery.room - more.width - gallery.widthOf(now) - gallery.gap
            return [...fit.filter(entry => (room -= gallery.widthOf(entry) + gallery.gap) >= 0), now]
        }
        return fit
    }
    implicitWidth: row.implicitWidth
    implicitHeight: Math.round(Kirigami.Units.gridUnit * 1.9)

    Row {
        id: row
        spacing: gallery.gap
        height: parent.height
        Repeater {
            model: gallery.shownChoices
            ToolButton {
                id: choice
                required property var modelData
                height: row.height
                width: gallery.widthOf(modelData)
                Accessible.name: modelData.text
                // The style lights only one that can be checked.
                checkable: modelData.id === gallery.current
                checked: checkable
                focusPolicy: Qt.TabFocus
                display: AbstractButton.IconOnly
                onClicked: {
                    checked = Qt.binding(() => checkable)
                    gallery.picked(modelData)
                }
                contentItem: Row {
                    leftPadding: Kirigami.Units.smallSpacing / 2
                    spacing: Kirigami.Units.smallSpacing
                    Loader {
                        readonly property var entry: choice.modelData
                        readonly property bool playing: choice.hovered || choice.visualFocus
                        width: gallery.pictureWidth
                        // Given its width, a picture knows its height.
                        onLoaded: item.width = Qt.binding(() => gallery.pictureWidth)
                        anchors.verticalCenter: parent.verticalCenter
                        sourceComponent: gallery.picture
                    }
                    Label { text: choice.modelData.text; anchors.verticalCenter: parent.verticalCenter }
                }
            }
        }
        Office.TipToolButton {
            id: more
            height: row.height
            icon.name: "arrow-down"
            icon.width: Kirigami.Units.iconSizes.small
            icon.height: Kirigami.Units.iconSizes.small
            display: AbstractButton.IconOnly
            focusPolicy: Qt.TabFocus
            text: gallery.moreText
            down: pressed || all.shown
            ToolTip.visible: hovered && !all.shown
            onClicked: all.shown ? all.item.close() : all.load().open()
        }
    }
    Office.MenuLoader {
        id: all
        sourceComponent: gallery.popup
        onLoaded: {
            item.parent = gallery
            item.y = Qt.binding(() => gallery.height)
            item.closePolicy = Popup.CloseOnPressOutsideParent
        }
    }
}
