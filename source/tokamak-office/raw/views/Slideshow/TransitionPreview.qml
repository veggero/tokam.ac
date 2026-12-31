// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import org.kde.kirigami as Kirigami
import Office as Office

// A small picture of a transition, half way, that plays while `playing`:
//   TransitionPreview { transition: ({ type, subtype, direction, color }); playing: hover.hovered }
// Between two drawn slides, or `from` and `to`, the sources of two pictures.
Item {
    id: preview

    property var transition: ({})
    property bool playing: false
    property real duration: 1100
    property url from: preview.drawn(Kirigami.Theme.backgroundColor, Kirigami.Theme.textColor, 0)
    property url to: preview.drawn(Kirigami.Theme.highlightColor, Kirigami.Theme.highlightedTextColor, 1)
    // Where it stands while it does not play.
    property real still: 0.45
    implicitWidth: Kirigami.Units.gridUnit * 4
    implicitHeight: Math.round(implicitWidth * 9 / 16)

    // The same address for every preview: they share the picture.
    function drawn(page, ink, which) {
        const p = String(page), i = String(ink)
        const body = which === 0
            ? `<circle cx="48" cy="45" r="22" fill="${i}" fill-opacity=".45"/><rect x="84" y="28" width="58" height="10" rx="3" fill="${i}" fill-opacity=".6"/><rect x="84" y="46" width="44" height="7" rx="3" fill="${i}" fill-opacity=".35"/><rect x="84" y="59" width="50" height="7" rx="3" fill="${i}" fill-opacity=".35"/>`
            : `<rect x="18" y="20" width="70" height="11" rx="3" fill="${i}" fill-opacity=".9"/><rect x="18" y="50" width="16" height="22" fill="${i}" fill-opacity=".6"/><rect x="40" y="42" width="16" height="30" fill="${i}" fill-opacity=".75"/><rect x="62" y="36" width="16" height="36" fill="${i}" fill-opacity=".9"/><circle cx="118" cy="52" r="19" fill="${i}" fill-opacity=".6"/>`
        return "data:image/svg+xml," + encodeURIComponent(`<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 160 90"><rect width="160" height="90" fill="${p}"/>${body}</svg>`)
    }

    component Slide: Image {
        anchors.fill: parent
        sourceSize: Qt.size(320, 180)
        smooth: true
    }
    Slide { id: fromPicture; source: preview.from }
    Slide { id: toPicture; source: preview.to }
    Office.SlideTransition {
        id: effect
        anchors.fill: parent
        visible: preview.transition.type > 0 && fromPicture.status === Image.Ready && toPicture.status === Image.Ready
        transition: preview.transition
        from: fromPicture
        to: toPicture
        progress: preview.still
    }
    SequentialAnimation {
        id: run
        running: preview.playing && preview.visible
        loops: Animation.Infinite
        NumberAnimation { target: effect; property: "progress"; from: 0; to: 1; duration: preview.duration; easing.type: effect.kind.eased ? Easing.InOutCubic : Easing.Linear }
        PauseAnimation { duration: 500 }
        onStopped: effect.progress = Qt.binding(() => preview.still)
    }
    Rectangle {
        anchors.fill: parent
        color: "transparent"
        border.color: Qt.alpha(Kirigami.Theme.textColor, 0.25)
    }
}
