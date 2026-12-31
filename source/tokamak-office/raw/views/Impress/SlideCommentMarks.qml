// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import org.kde.kirigami as Kirigami
import Office as Office

// Where on the slide its comments are, by their numbers beside it: a click picks one, and a drag moves it.
Item {
    id: marks

    required property Office.CommentsColumn column
    readonly property Item view: marks.column.view

    Repeater {
        model: marks.column.shown
        Kirigami.Badge {
            id: mark
            required property int index
            required property var modelData
            readonly property bool current: marks.column.current === mark.modelData.id
            readonly property var at: marks.column.placeOf(mark.modelData)
            readonly property point home: {
                // These are what it moves with.
                marks.view.pages; marks.view.scrollX; marks.view.scrollY; marks.view.zoom
                const place = marks.view.toView(Qt.rect(mark.at[0] ?? 0, mark.at[1] ?? 0, 1, 1))
                return Qt.point(Math.round(place.x), Math.round(place.y))
            }
            x: mark.home.x + (drag.active ? drag.activeTranslation.x : 0)
            y: mark.home.y + (drag.active ? drag.activeTranslation.y : 0)
            z: mark.current ? 1 : 0
            text: mark.index + 1
            icon.name: "edit-comment"
            type: mark.current ? Kirigami.Badge.Information : Kirigami.Badge.Warning
            Accessible.name: i18n("Comment %1", mark.index + 1)
            HoverHandler { cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: marks.column.take(mark.modelData) }
            DragHandler {
                id: drag
                target: null
                // Its own is back to nothing when it is let go.
                property vector2d way
                onActiveTranslationChanged: if (active) drag.way = activeTranslation
                onActiveChanged: {
                    if (active) return marks.column.current = mark.modelData.id
                    const slide = marks.view.toView(Qt.rect(0, 0, marks.column.document.size.width, marks.column.document.size.height))
                    const twips = marks.column.document.size.width / slide.width
                    marks.column.document.run("EditAnnotation", { Id: mark.modelData.id,
                        PositionX: Math.round((mark.home.x + way.x - slide.x) * twips), PositionY: Math.round((mark.home.y + way.y - slide.y) * twips) })
                }
            }
        }
    }
}
