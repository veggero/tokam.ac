// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Shapes
import org.kde.kirigami as Kirigami
import Office as Office

// The pages the sheet is printed on, over its cells. The lines between them are dragged.
Item {
    id: root

    required property Item calc
    readonly property Office.OfficeDocument document: Office.Editing.document
    readonly property Item view: Office.Editing.view
    readonly property var found: query.value ?? { columns: [], rows: [], pages: [] }
    // The cells in sight, as thousands of pages may not be.
    readonly property rect sight: {
        root.calc.placeOf(Qt.rect(0, 0, 1, 1))
        const from = root.view.cellAt(Qt.point(0, 0)), to = root.view.cellAt(Qt.point(root.width, root.height))
        return Qt.rect(Math.min(from.x, to.x), from.y, Math.abs(to.x - from.x) + 1, to.y - from.y + 1)
    }
    readonly property var shown: root.found.pages.filter(page => page.x < sight.x + sight.width && page.x + page.width > sight.x && page.y < sight.y + sight.height && page.y + page.height > sight.y)
    // All that is printed.
    readonly property rect printed: {
        const pages = root.found.pages, least = name => Math.min(...pages.map(page => page[name])), most = (name, size) => Math.max(...pages.map(page => page[name] + page[size]))
        return pages.length ? root.calc.placeOf(Qt.rect(least("x"), least("y"), most("x", "width") - least("x"), most("y", "height") - least("y"))) : Qt.rect(0, 0, 0, 0)
    }

    Office.OfficeQuery { id: query; document: root.document; script: "pages.breaks"; arguments: ({ part: root.document.part }); follows: Office.OfficeQuery.Content; active: root.visible }

    component Shade: Rectangle { visible: root.found.pages.length > 0; color: Qt.alpha(Kirigami.Theme.textColor, 0.12) }
    Shade { width: parent.width; height: root.printed.y }
    Shade { y: root.printed.y + root.printed.height; width: parent.width; height: parent.height - y }
    Shade { y: root.printed.y; width: root.printed.x; height: root.printed.height }
    Shade { x: root.printed.x + root.printed.width; y: root.printed.y; width: parent.width - x; height: root.printed.height }

    Repeater {
        model: root.shown
        Item {
            id: page
            required property var modelData
            readonly property rect at: root.calc.placeOf(Qt.rect(page.modelData.x, page.modelData.y, page.modelData.width, page.modelData.height))
            x: Math.max(0, at.x)
            y: Math.max(0, at.y)
            width: Math.min(root.width, at.x + at.width) - x
            height: Math.min(root.height, at.y + at.height) - y
            clip: true
            Label {
                anchors.centerIn: parent
                text: i18n("Page %1", page.modelData.number)
                font.pointSize: Kirigami.Theme.defaultFont.pointSize * 3
                opacity: 0.35
            }
        }
    }

    component Edges: Repeater {
        id: edges
        required property bool rows
        model: (edges.rows ? root.found.rows : root.found.columns).filter(one => edges.rows ? one.at >= root.sight.y && one.at <= root.sight.y + root.sight.height : one.at >= root.sight.x && one.at <= root.sight.x + root.sight.width)
        MouseArea {
            id: edge
            required property var modelData
            // The row or column that begins the page, as it is dragged another.
            property int to: edge.modelData.at
            function placeOf(index) { return root.calc.placeOf(edges.rows ? Qt.rect(0, index, 1, 1) : Qt.rect(index, 0, 1, 1)) }
            readonly property rect at: edge.placeOf(edge.to)
            x: edges.rows ? 0 : Math.round(edge.at.x) - 4
            y: edges.rows ? Math.round(edge.at.y) - 4 : 0
            width: edges.rows ? root.width : 8
            height: edges.rows ? 8 : root.height
            cursorShape: edges.rows ? Qt.SplitVCursor : Qt.SplitHCursor
            preventStealing: true
            onPositionChanged: (event) => {
                const point = edge.mapToItem(root, event.x, event.y), cell = root.view.cellAt(point), index = edges.rows ? cell.y : cell.x, place = edge.placeOf(index)
                edge.to = Math.max(1, index + (edges.rows ? point.y > place.y + place.height / 2 : point.x > place.x + place.width / 2))
            }
            onReleased: {
                if (edge.to === edge.modelData.at) return
                const pages = root.found.pages, inside = pages.some(page => edges.rows ? edge.to > page.y && edge.to < page.y + page.height : edge.to > page.x && edge.to < page.x + page.width)
                root.document.call("pages.moveBreak", { rows: edges.rows, from: edge.modelData.at, to: inside ? edge.to : -1, title: i18n("Move Page Break") }, () => query.refresh())
                if (!inside) edge.to = edge.modelData.at
            }
            Shape {
                x: edges.rows ? 0 : 4
                y: edges.rows ? 4 : 0
                ShapePath {
                    strokeColor: Kirigami.Theme.highlightColor
                    strokeWidth: 2
                    strokeStyle: edge.modelData.manual || edge.pressed ? ShapePath.SolidLine : ShapePath.DashLine
                    dashPattern: [4, 3]
                    PathLine { x: edges.rows ? edge.width : 0; y: edges.rows ? 0 : edge.height }
                }
            }
        }
    }
    Edges { rows: false }
    Edges { rows: true }
}
