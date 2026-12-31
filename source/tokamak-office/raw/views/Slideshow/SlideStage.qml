// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import Office as Office

// The slide a show is at, as large as there is room for, with all that moves on it:
//   SlideStage { show: slideShow }
Item {
    id: stage

    required property Office.SlideShow show
    // Whether its videos are there: not in the small copy the presenter sees.
    property bool plays: true
    // Whether a click on a video is its own.
    property bool clickable: true
    // Where the slide is.
    readonly property alias page: page
    readonly property real aspect: stage.show.deck?.aspect ?? 16 / 9
    default property alias over: over.data
    // A place on it, in parts of the slide.
    function partOf(point) {
        const at = page.mapFromItem(stage, point)
        return Qt.point(at.x / page.width, at.y / page.height)
    }

    Item {
        id: page
        // On whole pixels, for the letters to be as sharp as they were drawn.
        readonly property real pixel: 1 / Screen.devicePixelRatio
        // Less than two of them are no stripe beside it.
        readonly property bool fits: Math.abs(stage.width - stage.height * stage.aspect) < 2 * pixel
        width: fits ? stage.width : Math.round(Math.min(stage.width, stage.height * stage.aspect) / pixel) * pixel
        height: fits ? stage.height : Math.round(Math.min(stage.height, stage.width / stage.aspect) / pixel) * pixel
        x: Math.round((stage.width - width) / 2 / pixel) * pixel
        y: Math.round((stage.height - height) / 2 / pixel) * pixel
        clip: true
        visible: stage.show.state === Office.SlideShow.Showing

        component Side: Office.SlideCanvas {
            anchors.fill: parent
            // The one under it is drawn too: its pictures are there when it comes up.
            z: play === stage.show.play ? 1 : 0
            clip: true
            layer.enabled: stage.show.changing
            visible: !stage.show.changing
        }
        Side { id: first; play: stage.show.first }
        Side { id: second; play: stage.show.second }
        Loader {
            anchors.fill: parent
            z: 2
            active: stage.show.changing
            sourceComponent: Office.SlideTransition {
                transition: stage.show.transition
                from: stage.show.play === first.play ? second : first
                to: stage.show.play === first.play ? first : second
                progress: {
                    const p = stage.show.progress
                    return !kind.eased ? p : p < 0.5 ? 4 * p * p * p : 1 - Math.pow(2 - 2 * p, 3) / 2
                }
            }
        }
        Repeater {
            model: stage.plays && !stage.show.changing ? stage.show.play.media : []
            Loader {
                id: playing
                required property var modelData
                property var place: ({ rect: modelData.rect, opacity: 1, rotation: 0 })
                function follow() { playing.place = stage.show.play.placeOf(playing.modelData.shape, playing.modelData.rect) }
                Connections { target: stage.show.play; function onChanged() { playing.follow() } }
                z: 3
                x: place.rect.x * page.width
                y: place.rect.y * page.height
                width: place.rect.width * page.width
                height: place.rect.height * page.height
                opacity: place.opacity
                visible: opacity > 0
                rotation: place.rotation
                Component.onCompleted: { follow(); setSource(Qt.resolvedUrl("ShowMedia.qml"), { media: modelData, stage: stage }) }
            }
        }
        Item { id: over; anchors.fill: parent; z: 4 }
    }
    Rectangle {
        anchors.fill: parent
        visible: stage.show.blank.a > 0
        color: stage.show.blank
        // Who presents still sees what is under it.
        opacity: stage.plays ? 1 : 0.6
    }
}
