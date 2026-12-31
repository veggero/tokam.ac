// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import org.kde.kirigami as Kirigami
import Office as Office

// The words the comments beside a text are about, over the text; a click on them picks the comment, and another leaves it.
Item {
    id: marks

    required property Office.CommentsColumn column
    readonly property Item view: marks.column.view

    Repeater {
        model: marks.visible ? marks.column.threads.threads.filter(thread => !thread.resolved) : []
        Repeater {
            id: words
            required property var modelData
            readonly property bool current: marks.column.current === words.modelData.id
            model: String(words.modelData.raw.textRange ?? "").split(";").map(piece => marks.column.numbers(piece)).filter(piece => piece.length === 4)
            Rectangle {
                required property var modelData
                readonly property rect at: {
                    // These are what it moves with.
                    marks.view.scrollX; marks.view.scrollY; marks.view.zoom; marks.view.contentWidth
                    return marks.view.toView(Qt.rect(modelData[0], modelData[1], modelData[2], modelData[3]))
                }
                x: at.x
                y: at.y
                width: at.width
                height: at.height
                visible: y < marks.height && y + height > 0
                // The page is white whatever the scheme.
                color: Qt.alpha("#f6d32d", words.current ? 0.5 : 0.25)
                TapHandler {
                    gesturePolicy: TapHandler.DragThreshold
                    onTapped: marks.column.current = words.current ? "" : words.modelData.id
                }
            }
        }
    }
}
