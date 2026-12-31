// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Shapes
import org.kde.kirigami as Kirigami
import Office as Office

// The document itself with what moves over it: the caret, the outline and the
// handles of a selected object, the scroll bars. What only one kind of document
// has over it (the cell cursor, comments) goes in as its children.
Item {
    id: area

    property Office.OfficeDocument document: Office.Editing.document
    readonly property alias view: view
    property alias margin: view.margin
    default property alias overlays: overlay.data
    // Room at the right of the document for what goes beside it (comments), left of the scroll bar.
    property real besideWidth: 0
    property alias beside: beside.data
    // The pages are white whatever the colours around them, unless asked for in Settings; a sheet has the window's.
    readonly property bool sheet: area.document?.kind === Office.OfficeDocument.Spreadsheet
    readonly property bool darkPages: (Office.AppSettings.darkPages || area.sheet) && Kirigami.ColorUtils.brightnessForColor(Kirigami.Theme.backgroundColor) === Kirigami.ColorUtils.Dark

    // A text without pages: all of the view is its paper.
    property bool pageless: false

    // What goes away with it when that shows something else: more than the document, if there is something around it.
    property Office.PageStack leaf: paper
    // Something else of the document comes in the view, from the side of what is after it with `forward`: work(done) shows
    // it and calls done(). It comes once it is drawn, or at last after a moment.
    function change(forward: bool, work) {
        area.leaf.change(forward, done => {
            late.done = done
            late.restart()
            work(() => view.tellWhenDrawn())
        })
    }
    // done() once all that is seen of the document is drawn, or at last after a moment.
    function whenDrawn(done) {
        late.done = done
        late.restart()
        view.tellWhenDrawn()
    }
    Timer {
        id: late
        property var done
        interval: 600
        onTriggered: { late.stop(); late.done() }
    }
    Connections { target: view; function onDrawn() { if (late.running) late.triggered() } }

    // The style's area behind a document.
    Pane {
        anchors.fill: parent
        Kirigami.Theme.colorSet: Kirigami.Theme.View
        Kirigami.Theme.inherit: false
    }
    Rectangle {
        anchors.fill: parent
        color: area.darkPages ? "black" : "white"
        opacity: area.pageless ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Kirigami.Units.longDuration } }
    }
    Office.PageStack {
        id: paper
        anchors.fill: parent
        anchors.rightMargin: (down.visible ? down.width : 0) + area.besideWidth
        anchors.bottomMargin: across.visible ? across.height : 0
        clip: true
        focus: true
        currentIndex: 0

        Item {
            // The edges of the paper.
            Item {
                anchors.fill: view
                clip: true
                Repeater {
                    model: area.sheet || area.pageless ? [] : view.pages
                    Kirigami.ShadowedRectangle {
                        required property var modelData
                        x: modelData.rect.x - 1
                        y: modelData.rect.y - 1
                        width: modelData.rect.width + 2
                        height: modelData.rect.height + 2
                        color: area.darkPages ? "black" : "white"
                        border.width: 1
                        border.color: Qt.rgba(0.04, 0.06, 0.11, 0.14)
                        shadow.size: Kirigami.Units.gridUnit
                        shadow.yOffset: 4
                        shadow.color: Qt.rgba(0.04, 0.06, 0.11, 0.16)
                    }
                }
            }

            Office.FingerScroller {
                id: fingers
                anchors.fill: view
                onMoved: { view.scrollX = fingers.contentX; view.scrollY = fingers.contentY }
                Connections { target: view; function onScrolled() { fingers.follow(view.room, Qt.point(view.scrollX, view.scrollY)) } }
            }
            Office.DocumentView {
                id: view
                scroller: fingers
                anchors.fill: parent
                document: area.document
                focus: true
                smoothScrolling: Office.AppSettings.smoothScrolling
                selectionColor: Qt.alpha(Kirigami.Theme.highlightColor, area.sheet ? 0.14 : 0.3)
                accentColor: Kirigami.Theme.highlightColor
                onImagesDropped: (images, at) => { for (const image of images) Office.Editing.editor.run("InsertGraphic", { FileName: String(image) }, at) }
                onFilesDropped: (files) => { for (const file of files) Office.Editing.editor?.openRequested(file) }

                PinchHandler {
                    target: null
                    property real from: 1
                    onActiveChanged: if (active) from = view.zoom
                    onScaleChanged: if (active) view.zoomAt(from * activeScale, centroid.position)
                }

                Item {
                    id: overlay
                    anchors.fill: parent

                    Rectangle {
                        id: caret
                        x: Math.round(view.caret.x)
                        y: view.caret.y
                        width: Math.max(1, Math.min(3, Math.round(view.caret.height / 18)))
                        height: view.caret.height
                        color: area.darkPages ? "white" : "black"
                        visible: view.caretVisible && view.activeFocus && !(blink.running && !blink.lit)
                        Timer {
                            id: blink
                            property bool lit: true
                            interval: Math.max(1, Qt.styleHints.cursorFlashTime / 2)
                            repeat: true
                            running: view.caretVisible && view.activeFocus && Qt.styleHints.cursorFlashTime > 0
                            onTriggered: lit = !lit
                        }
                        // It stays lit while it moves.
                        onXChanged: { blink.lit = true; if (blink.running) blink.restart() }
                        onYChanged: { blink.lit = true; if (blink.running) blink.restart() }
                    }

                    Office.TurnHandle { id: turning; view: view }
                    Item {
                        id: object
                        readonly property var held: view.object
                        readonly property rect at: held.rect ?? Qt.rect(0, 0, 0, 0)
                        visible: held.rect !== undefined
                        // Of a line there are only the ends and the bends.
                        readonly property bool line: held.handles?.length > 0 && !held.handles.some(one => one.kind === "rectangle")
                        Rectangle {
                            visible: !turning.tilted && !object.line
                            readonly property rect shown: view.dragged.width > 0 ? view.dragged : object.at
                            x: Math.round(shown.x)
                            y: Math.round(shown.y)
                            width: Math.round(shown.width)
                            height: Math.round(shown.height)
                            color: "transparent"
                            border.color: Kirigami.Theme.highlightColor
                            border.width: 1
                        }
                        // Pulling a point of a line, the line from the points next to it.
                        Shape {
                            id: pulling
                            readonly property int index: view.pulled.index ?? -1
                            readonly property var points: object.held.handles ?? []
                            // The third of a connector (24) is its bend.
                            readonly property var ends: (object.held.type === 24 ? [[1], [0]][pulling.index] ?? [] : [pulling.index - 1, pulling.index + 1])
                                .filter(other => pulling.points[pulling.index]?.kind === "poly" && pulling.points[other]?.kind === "poly").map(other => pulling.points[other].point)
                            visible: pulling.ends.length > 0
                            ShapePath {
                                strokeColor: Kirigami.Theme.highlightColor
                                fillColor: "transparent"
                                PathPolyline { path: pulling.ends.length ? [pulling.ends[0], view.pulled.to, ...pulling.ends.slice(1)] : [] }
                            }
                        }
                        // Where a connector takes hold of the object under it.
                        Repeater {
                            model: view.pulled.glue ?? []
                            Rectangle {
                                required property point modelData
                                width: 7
                                height: 7
                                radius: width / 2
                                x: Math.round(modelData.x - width / 2)
                                y: Math.round(modelData.y - height / 2)
                                color: Kirigami.Theme.highlightColor
                                border.color: "white"
                                border.width: 1
                            }
                        }
                        Repeater {
                            model: object.held.isCropMode ? [] : view.pulled.to ? [Object.assign({}, pulling.points[pulling.index], { point: view.pulled.to })] : view.dragged.width > 0 ? [] : object.held.handles ?? []
                            Rectangle {
                                required property var modelData
                                readonly property bool own: modelData.kind === "custom"
                                width: 9
                                height: 9
                                radius: own ? 1 : width / 2
                                rotation: own ? 45 : 0
                                x: Math.round(modelData.point.x - width / 2)
                                y: Math.round(modelData.point.y - height / 2)
                                color: own ? Kirigami.Theme.neutralTextColor : "white"
                                border.color: Kirigami.Theme.highlightColor
                                border.width: 1.5
                            }
                        }
                        Repeater {
                            model: view.dragged.width > 0 || !object.held.isCropMode ? [] : object.held.handles.filter(one => one.kind === "rectangle")
                            Office.CropHandle {
                                required property var modelData
                                number: modelData.number
                                x: Math.round(modelData.point.x)
                                y: Math.round(modelData.point.y)
                            }
                        }
                    }
                }
            }
        }
    }

    Item {
        id: beside
        anchors.top: parent.top
        anchors.bottom: paper.bottom
        anchors.left: paper.right
        width: area.besideWidth
        visible: width > 0
    }

    // How far down the find bar reaches, for what is to stay clear of it.
    readonly property real findBottom: findBar.shown ? findBar.implicitHeight : 0
    function find() { findBar.open(false) }
    function findNext(backward) { findBar.find(backward) }
    function replace() { findBar.open(true) }
    Office.FindBar {
        id: findBar
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.rightMargin: down.width + Kirigami.Units.largeSpacing
    }

    // Afterwards, as a bar makes room for itself beside the document and that says again how much of it is seen.
    Binding { target: down; property: "policy"; value: view.contentHeight > view.height + 1 ? ScrollBar.AlwaysOn : ScrollBar.AlwaysOff; delayed: true }
    Binding { target: across; property: "policy"; value: view.contentWidth > view.width + 1 ? ScrollBar.AlwaysOn : ScrollBar.AlwaysOff; delayed: true }
    ScrollBar {
        id: down
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.bottomMargin: across.visible ? across.height : 0
        orientation: Qt.Vertical
        size: view.height / view.contentHeight
        position: view.scrollY / view.contentHeight
        onPositionChanged: if (pressed) view.scrollY = position * view.contentHeight
    }
    ScrollBar {
        id: across
        anchors.left: parent.left
        anchors.right: paper.right
        anchors.bottom: parent.bottom
        orientation: Qt.Horizontal
        size: view.width / view.contentWidth
        position: view.scrollX / view.contentWidth
        onPositionChanged: if (pressed) view.scrollX = position * view.contentWidth
    }
}
