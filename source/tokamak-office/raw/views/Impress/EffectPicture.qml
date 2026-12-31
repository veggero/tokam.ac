// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Shapes
import org.kde.kirigami as Kirigami
import Office as Office

// What an effect does, on a small square in the colour of its class: stopped half way, moving while
// `playing`. One along a path is drawn as its path, one of a sound or a video as its button.
//   EffectPicture { effect: "ooo-entrance-fly-in"; variant: "from-left"; path }
Item {
    id: picture

    property string effect: ""
    property string variant: ""
    // For one that moves along a path.
    property string path: ""
    // entrance, emphasis, exit, path or media.
    property string kind: ""
    property bool playing: false
    property real duration: 900
    // Over the colour of its class, on a row that is lit.
    property color ink: "transparent"
    readonly property color own: picture.ink.a > 0 ? picture.ink : picture.colorOf(picture.kind)
    implicitWidth: Kirigami.Units.iconSizes.large
    implicitHeight: implicitWidth

    function colorOf(kind) {
        return kind === "entrance" ? Kirigami.Theme.positiveTextColor : kind === "emphasis" ? Kirigami.Theme.neutralTextColor : kind === "exit" ? Kirigami.Theme.negativeTextColor : Kirigami.Theme.activeTextColor
    }

    property real moment: picture.still
    readonly property real still: picture.kind === "emphasis" ? 0.5 : picture.kind === "exit" ? 0.42 : 0.58
    SequentialAnimation {
        running: picture.playing && picture.visible && picture.kind !== "media" && picture.effect !== ""
        loops: Animation.Infinite
        NumberAnimation { target: picture; property: "moment"; from: 0; to: 1; duration: picture.duration }
        PauseAnimation { duration: 450 }
        onStopped: picture.moment = Qt.binding(() => picture.still)
    }

    readonly property bool moves: picture.kind === "path"
    readonly property var look: picture.moves || picture.kind === "media" || !picture.effect ? ({}) : Office.EffectLooks.look(picture.effect, picture.variant, picture.moment)
    readonly property real side: Math.min(picture.width, picture.height)

    // None.
    Rectangle {
        visible: picture.effect === ""
        anchors.centerIn: parent
        width: picture.side * 0.8
        height: 1
        rotation: -45
        color: Qt.alpha(Kirigami.Theme.textColor, 0.35)
        antialiasing: true
    }
    Kirigami.Icon {
        visible: picture.kind === "media"
        anchors.fill: parent
        anchors.margins: picture.side * 0.12
        source: picture.effect.endsWith("stop") ? "media-playback-stop" : picture.effect.endsWith("pause") ? "media-playback-pause" : "media-playback-start"
    }

    // Everything else is drawn on a hundred by a hundred.
    Item {
        id: field
        visible: picture.effect !== "" && picture.kind !== "media"
        width: 100
        height: 100
        anchors.centerIn: parent
        scale: picture.side / 100
        clip: !picture.moves

        // Where the square is before it goes, or after it comes.
        Rectangle {
            visible: !picture.moves && picture.kind !== "emphasis" && picture.look.letter === undefined
            anchors.centerIn: parent
            width: 56
            height: 56
            radius: 6
            color: "transparent"
            border.width: 3
            border.color: Qt.alpha(picture.ink.a > 0 ? picture.ink : Kirigami.Theme.textColor, 0.25)
        }
        Repeater {
            // Not made anew at every moment.
            readonly property bool trails: !!picture.look.trail
            model: trails ? [0.24, 0.12] : []
            Square {
                required property real modelData
                readonly property real then: Math.max(0, Math.min(1, picture.moment - modelData))
                look: Office.EffectLooks.look(picture.effect, picture.variant, then)
                fade: modelData > 0.2 ? 0.18 : 0.35
            }
        }
        Square { visible: !picture.moves; look: picture.look }

        Loader {
            active: picture.moves && picture.path !== ""
            anchors.fill: parent
            sourceComponent: Item {
                id: way
                readonly property string drawn: Office.MotionPaths.fitted(picture.path, 100, 14)
                Shape {
                    anchors.fill: parent
                    preferredRendererType: Shape.CurveRenderer
                    ShapePath {
                        strokeColor: picture.own
                        strokeWidth: 5
                        fillColor: "transparent"
                        capStyle: ShapePath.RoundCap
                        joinStyle: ShapePath.RoundJoin
                        PathSvg { path: way.drawn }
                    }
                }
                PathInterpolator {
                    id: walker
                    path: Path { PathSvg { path: way.drawn } }
                    progress: picture.playing ? picture.moment : 1
                }
                Rectangle {
                    x: walker.x - width / 2
                    y: walker.y - height / 2
                    width: 22
                    height: 22
                    radius: 11
                    color: picture.own
                }
            }
        }
    }

    // The square, or a letter for what only text does, as `look` says.
    component Square: Item {
        id: square
        property var look: ({})
        property real fade: 1
        readonly property color color: {
            const other = picture.ink.a > 0 ? picture.ink : Kirigami.Theme.highlightColor
            let color = square.look.tint ? Kirigami.ColorUtils.linearInterpolation(picture.own, other, square.look.tint) : picture.own
            if (square.look.shade) color = Kirigami.ColorUtils.linearInterpolation(color, square.look.shade > 0 ? "black" : "white", Math.abs(square.look.shade))
            return square.look.grey ? Kirigami.ColorUtils.linearInterpolation(color, "#808080", square.look.grey) : color
        }
        width: 56
        height: 56
        x: 22 + (square.look.x ?? 0) * 100
        y: 22 + (square.look.y ?? 0) * 100
        opacity: (square.look.opacity ?? 1) * square.fade
        rotation: square.look.angle ?? 0
        transform: [
            Scale { origin.x: 28; origin.y: 28; xScale: (square.look.size ?? 1) * (square.look.stretch ?? 1); yScale: (square.look.size ?? 1) * (square.look.height ?? 1) },
            Matrix4x4 {
                readonly property real lean: -Math.tan((square.look.lean ?? 0) * Math.PI / 180)
                matrix: Qt.matrix4x4(1, lean, 0, -28 * lean, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1)
            }
        ]

        Rectangle {
            visible: square.look.mask === undefined && square.look.letter === undefined && !square.look.lines
            anchors.fill: parent
            radius: 6
            antialiasing: true
            color: square.look.hollow ? "transparent" : square.color
            border.width: square.look.hollow ? 9 : 0
            border.color: square.color
        }
        Loader {
            active: !!square.look.mask
            sourceComponent: Shape {
                width: 100
                height: 100
                transformOrigin: Item.TopLeft
                scale: 0.56
                // Within the square.
                clip: true
                ShapePath {
                    strokeWidth: -1
                    fillColor: square.color
                    PathSvg { path: square.look.mask ?? "" }
                }
            }
        }
        // What rolls by is text.
        Column {
            visible: !!square.look.lines
            anchors.centerIn: parent
            spacing: 7
            Repeater {
                model: [40, 56, 48, 32]
                Rectangle { required property real modelData; width: modelData; height: 8; radius: 4; color: square.color; anchors.horizontalCenter: parent?.horizontalCenter }
            }
        }
        Text {
            visible: square.look.letter !== undefined
            anchors.centerIn: parent
            text: square.look.letter ?? ""
            color: square.color
            renderType: Text.CurveRendering
            font.pixelSize: 84
            font.family: square.look.serif ? "serif" : Kirigami.Theme.defaultFont.family
            font.weight: square.look.bold ? Font.Black : Font.Normal
            font.italic: square.look.italic ?? false
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 8
                width: parent.width * (square.look.underline ?? 0)
                height: 7
                color: square.color
            }
        }
        // Light around it.
        Repeater {
            model: square.look.rays ? 8 : 0
            Rectangle {
                required property int index
                x: 25
                y: -20
                width: 6
                height: 12
                radius: 3
                opacity: square.look.rays ?? 0
                color: square.color
                transform: Rotation { origin.x: 3; origin.y: 48; angle: index * 45 }
            }
        }
        Rectangle {
            visible: !!square.look.rings
            anchors.centerIn: parent
            width: 24
            height: 24
            radius: 3
            color: "transparent"
            border.width: 4
            border.color: Qt.alpha(Kirigami.Theme.backgroundColor, 0.75)
        }
    }
}
