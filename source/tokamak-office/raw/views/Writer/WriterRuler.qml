// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import org.kde.kirigami as Kirigami
import Office as Office

// The ruler over a text: the page the caret is on, its margins, and the
// indents and tab stops of the paragraph. All of them are dragged; a click
// in between sets a tab stop, and one pulled off the ruler goes. Things stop at
// round measures, freely while Shift is held.
Item {
    id: ruler

    required property Item writer
    readonly property Item view: ruler.writer.view
    readonly property var place: ruler.writer.place
    readonly property var page: ruler.writer.page
    // Where what is dragged is, over the document too, or -1.
    property real guide: -1

    // Pixels in 1/100 mm.
    readonly property real scale: { ruler.view.zoom; return ruler.view.scale() * 1440 / 2540 }
    readonly property var caret: ruler.view.caretPlace
    readonly property var pages: ruler.writer.document.pages
    readonly property int caretPage: {
        const middle = Qt.point(ruler.caret.x + ruler.caret.width / 2, ruler.caret.y + ruler.caret.height / 2)
        return Math.max(0, ruler.pages.findIndex(page => middle.x >= page.x && middle.x <= page.x + page.width && middle.y >= page.y && middle.y <= page.y + page.height))
    }
    readonly property rect sheet: {
        ruler.view.scrollX; ruler.view.zoom; ruler.view.width; ruler.view.contentWidth; ruler.view.layout
        return ruler.pages.length > ruler.caretPage ? ruler.view.toView(ruler.pages[ruler.caretPage]) : Qt.rect(0, 0, 0, 0)
    }
    readonly property bool swapped: !!ruler.page.mirrored && ruler.caretPage % 2 === 1
    readonly property real leftMargin: (ruler.swapped ? ruler.page.right : ruler.page.left) ?? 0 ?? 0
    readonly property real rightMargin: (ruler.swapped ? ruler.page.left : ruler.page.right) ?? 0
    readonly property real bodyLeft: ruler.sheet.x + ruler.leftMargin * ruler.scale
    readonly property real bodyRight: ruler.sheet.x + ruler.sheet.width - ruler.rightMargin * ruler.scale
    // The column the caret is in, of the page's.
    readonly property int columns: ruler.page.columns ?? 1
    readonly property real gap: (ruler.page.gap ?? 0) * ruler.scale
    readonly property real columnWidth: (ruler.bodyRight - ruler.bodyLeft - ruler.gap * (ruler.columns - 1)) / ruler.columns
    readonly property int column: Math.max(0, Math.min(ruler.columns - 1, Math.floor((ruler.view.caret.x - ruler.bodyLeft) / (ruler.columnWidth + ruler.gap))))
    readonly property real start: ruler.bodyLeft + ruler.column * (ruler.columnWidth + ruler.gap)
    readonly property real end: ruler.start + ruler.columnWidth
    readonly property bool inBody: ruler.place.inBody ?? false

    // What its numbers count, and the parts between two.
    readonly property bool inches: Office.Units.name === "in"
    readonly property real unit: (ruler.inches ? 2540 : 1000) * ruler.scale
    readonly property int parts: ruler.inches ? 8 : 2
    readonly property int every: ruler.unit < 14 ? 5 : ruler.unit < 24 ? 2 : 1
    readonly property real snap: ruler.inches ? 2540 / 16 : 250
    function snapped(length, modifiers) { return Math.round(modifiers & Qt.ShiftModifier ? length : Math.round(length / ruler.snap) * ruler.snap) }
    function said(length) { return i18nc("a length and its unit", "%1 %2", (length / Office.Units.hundredths).toLocaleString(Qt.locale(), "f", Office.Units.decimals), Office.Units.name) }

    implicitHeight: Math.round(Kirigami.Units.gridUnit * 1.35)
    clip: true
    visible: ruler.page.width !== undefined

    Item {
        id: band
        x: Math.round(ruler.sheet.x)
        width: Math.round(ruler.sheet.width)
        height: parent.height - 1
    }
    // The margins, and the space between columns.
    Repeater {
        model: ruler.columns + 1
        Rectangle {
            required property int index
            readonly property real from: index === 0 ? ruler.sheet.x : ruler.bodyLeft + index * (ruler.columnWidth + ruler.gap) - ruler.gap
            readonly property real to: index === ruler.columns ? ruler.sheet.x + ruler.sheet.width : ruler.bodyLeft + index * (ruler.columnWidth + ruler.gap)
            x: Math.round(from)
            width: Math.round(to) - x
            height: band.height
            color: Qt.alpha(Kirigami.Theme.textColor, 0.08)
        }
    }
    Kirigami.Separator { anchors.bottom: parent.bottom; anchors.left: parent.left; anchors.right: parent.right }

    // The numbers, from the start of the column both ways.
    Repeater {
        readonly property int before: ruler.unit > 0 ? Math.floor((ruler.start - ruler.sheet.x) / ruler.unit * ruler.parts) : 0
        readonly property int after: ruler.unit > 0 ? Math.floor((ruler.sheet.x + ruler.sheet.width - ruler.start) / ruler.unit * ruler.parts) : 0
        id: marks
        model: Math.min(400, before + after + 1)
        Item {
            required property int index
            readonly property int at: index - marks.before
            readonly property bool whole: at % ruler.parts === 0
            readonly property bool numbered: whole && at !== 0 && (at / ruler.parts) % ruler.every === 0
            x: Math.round(ruler.start + at * ruler.unit / ruler.parts)
            height: band.height
            visible: x > ruler.sheet.x + 2 && x < ruler.sheet.x + ruler.sheet.width - 2 && (numbered || (ruler.unit / ruler.parts > 5 && at !== 0))
            Label {
                visible: parent.numbered
                anchors.centerIn: parent
                text: Math.abs(parent.at / ruler.parts)
                font: Kirigami.Theme.smallFont
                color: Kirigami.Theme.disabledTextColor
            }
            Rectangle {
                visible: !parent.numbered
                anchors.centerIn: parent
                width: 1
                height: !parent.whole && ruler.parts === 8 && parent.at % 4 !== 0 ? 3 : 6
                color: Kirigami.Theme.disabledTextColor
                opacity: 0.75
            }
        }
    }

    // Between the marks: a click sets a tab stop.
    MouseArea {
        x: Math.round(ruler.start)
        width: Math.round(ruler.columnWidth)
        height: parent.height
        enabled: ruler.inBody
        onClicked: (mouse) => {
            const at = ruler.snapped(mouse.x / ruler.scale, mouse.modifiers)
            ruler.setTabs([...ruler.tabs, { at: at, align: "LEFT" }])
        }
        onDoubleClicked: ruler.writer.document.run("ParagraphDialog")
        hoverEnabled: true
        ToolTip.text: i18n("Click to set a tab stop")
        ToolTip.visible: containsMouse && !stops.pointed
        ToolTip.delay: Kirigami.Units.toolTipDelay * 2
    }

    // An edge between the body and a margin.
    component MarginEdge: MouseArea {
        id: edge
        required property real place
        required property string text
        property real grabbed: 0
        signal moved(real by, int modifiers)
        signal dropped()
        x: Math.round(edge.place) - 3
        width: 7
        height: parent.height
        cursorShape: Qt.SplitHCursor
        hoverEnabled: true
        preventStealing: true
        onPressed: (mouse) => edge.grabbed = mapToItem(ruler, mouse.x, 0).x
        onPositionChanged: (mouse) => { if (pressed) edge.moved(mapToItem(ruler, mouse.x, 0).x - edge.grabbed, mouse.modifiers) }
        onReleased: { ruler.guide = -1; edge.dropped() }
        onCanceled: { ruler.guide = -1; edge.wanted = NaN }
        property real wanted: NaN
        ToolTip.text: edge.text
        ToolTip.visible: containsMouse || pressed
        ToolTip.delay: pressed ? 0 : Kirigami.Units.toolTipDelay
    }
    MarginEdge {
        id: leftEdge
        place: ruler.bodyLeft
        text: i18nc("a margin of the page and how wide it is", "Left margin: %1", ruler.said(isNaN(wanted) ? ruler.leftMargin : wanted))
        onMoved: (by, modifiers) => {
            wanted = Math.max(0, Math.min(ruler.page.width - ruler.rightMargin - 1000, ruler.snapped(ruler.leftMargin + by / ruler.scale, modifiers)))
            ruler.guide = ruler.sheet.x + wanted * ruler.scale
        }
        onDropped: {
            if (!isNaN(wanted)) ruler.writer.setPage(ruler.swapped ? { RightMargin: wanted } : { LeftMargin: wanted }, i18n("Left Margin"))
            wanted = NaN
        }
    }
    MarginEdge {
        id: rightEdge
        place: ruler.bodyRight
        text: i18nc("a margin of the page and how wide it is", "Right margin: %1", ruler.said(isNaN(wanted) ? ruler.rightMargin : wanted))
        onMoved: (by, modifiers) => {
            wanted = Math.max(0, Math.min(ruler.page.width - ruler.leftMargin - 1000, ruler.snapped(ruler.rightMargin - by / ruler.scale, modifiers)))
            ruler.guide = ruler.sheet.x + ruler.sheet.width - wanted * ruler.scale
        }
        onDropped: {
            if (!isNaN(wanted)) ruler.writer.setPage(ruler.swapped ? { LeftMargin: wanted } : { RightMargin: wanted }, i18n("Right Margin"))
            wanted = NaN
        }
    }

    // One of the triangles: an indent.
    component Indent: Item {
        id: indent
        required property real length
        required property string text
        // From the start of the column, or from its end.
        property bool fromEnd: false
        property bool below: true
        property real wanted: NaN
        readonly property real shown: isNaN(indent.wanted) ? indent.length : indent.wanted
        signal dropped(real length)
        visible: ruler.inBody
        x: Math.round((indent.fromEnd ? ruler.end - indent.shown * ruler.scale : ruler.start + indent.shown * ruler.scale) - width / 2)
        y: indent.below ? band.height - height : 0
        width: 12
        height: 9
        // Cut to half, its point is what is on the measure.
        clip: true
        Rectangle {
            width: 9
            height: 9
            rotation: 45
            anchors.horizontalCenter: parent.horizontalCenter
            y: indent.below ? 3 : -3
            color: dragging.pressed || dragging.containsMouse ? Kirigami.Theme.highlightColor : Kirigami.Theme.backgroundColor
            border.width: 1
            border.color: dragging.pressed || dragging.containsMouse ? Kirigami.Theme.highlightColor : Kirigami.ColorUtils.linearInterpolation(Kirigami.Theme.backgroundColor, Kirigami.Theme.textColor, 0.7)
            antialiasing: true
        }
        MouseArea {
            id: dragging
            anchors.fill: parent
            hoverEnabled: true
            preventStealing: true
            property real grabbed: 0
            onPressed: (mouse) => grabbed = mapToItem(ruler, mouse.x, 0).x - (indent.x + indent.width / 2)
            onPositionChanged: (mouse) => {
                if (!pressed) return
                const at = mapToItem(ruler, mouse.x, 0).x - grabbed
                indent.wanted = ruler.snapped((indent.fromEnd ? ruler.end - at : at - ruler.start) / ruler.scale, mouse.modifiers)
                ruler.guide = indent.fromEnd ? ruler.end - indent.wanted * ruler.scale : ruler.start + indent.wanted * ruler.scale
            }
            onReleased: {
                ruler.guide = -1
                if (!isNaN(indent.wanted)) indent.dropped(indent.wanted)
                indent.wanted = NaN
            }
            onCanceled: { ruler.guide = -1; indent.wanted = NaN }
            onDoubleClicked: ruler.writer.document.run("ParagraphDialog")
        }
        ToolTip.text: i18nc("an indent of the paragraph and how long it is", "%1: %2", indent.text, ruler.said(indent.shown))
        ToolTip.visible: dragging.containsMouse || dragging.pressed
        ToolTip.delay: dragging.pressed ? 0 : Kirigami.Units.toolTipDelay
    }

    readonly property var tabs: ruler.place.tabs ?? []
    function setTabs(tabs) {
        const places = new Map(tabs.map(tab => [tab.at, tab]))
        ruler.writer.setParagraph({ ParaTabStops: Array.from(places.values()).sort((a, b) => a.at - b.at) }, i18n("Tab Stops"), { tabs: Array.from(places.values()) })
    }
    Repeater {
        id: stops
        property bool pointed: false
        model: ruler.inBody ? ruler.tabs : []
        Item {
            id: stop
            required property int index
            required property var modelData
            property real wanted: NaN
            property bool off: false
            readonly property real shown: isNaN(stop.wanted) ? stop.modelData.at : stop.wanted
            readonly property string align: stop.modelData.align
            x: Math.round(ruler.start + stop.shown * ruler.scale) - 5
            width: 11
            height: band.height
            opacity: stop.off ? 0.3 : 1
            // An upright, and a foot on the side the words go.
            Rectangle { x: 4; width: 2; height: 7; y: parent.height - 9; color: stopArea.containsMouse ? Kirigami.Theme.highlightColor : Kirigami.Theme.textColor }
            Rectangle { x: stop.align === "RIGHT" ? 0 : stop.align === "LEFT" ? 4 : 1; width: stop.align === "LEFT" || stop.align === "RIGHT" ? 6 : 8; height: 2; y: parent.height - 3; color: stopArea.containsMouse ? Kirigami.Theme.highlightColor : Kirigami.Theme.textColor }
            Rectangle { visible: stop.align === "DECIMAL"; x: 8; y: parent.height - 7; width: 2; height: 2; color: Kirigami.Theme.textColor }
            MouseArea {
                id: stopArea
                anchors.fill: parent
                hoverEnabled: true
                preventStealing: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onContainsMouseChanged: stops.pointed = containsMouse
                onPressed: (mouse) => { if (mouse.button === Qt.RightButton) tabMenu.openFor(stop.index) }
                onPositionChanged: (mouse) => {
                    if (!(pressedButtons & Qt.LeftButton)) return
                    const at = mapToItem(ruler, mouse.x, mouse.y)
                    stop.wanted = Math.max(0, ruler.snapped((at.x - ruler.start) / ruler.scale, mouse.modifiers))
                    stop.off = at.y < -ruler.height || at.y > ruler.height * 2
                    ruler.guide = stop.off ? -1 : ruler.start + stop.wanted * ruler.scale
                }
                onReleased: {
                    ruler.guide = -1
                    if (isNaN(stop.wanted)) return
                    const others = ruler.tabs.filter((tab, i) => i !== stop.index)
                    ruler.setTabs(stop.off ? others : [...others, { at: stop.wanted, align: stop.align }])
                }
                onDoubleClicked: ruler.writer.document.run("ParagraphDialog")
            }
            ToolTip.text: i18nc("where a tab stop is", "Tab stop: %1", ruler.said(stop.shown))
            ToolTip.visible: stopArea.containsMouse || stopArea.pressed
            ToolTip.delay: stopArea.pressed ? 0 : Kirigami.Units.toolTipDelay
        }
    }
    Office.MenuLoader {
        id: tabMenu
        property int tab: -1
        function openFor(tab) { tabMenu.tab = tab; tabMenu.load().popup() }
        function align(align) { ruler.setTabs(ruler.tabs.map((tab, i) => i === tabMenu.tab ? { at: tab.at, align: align } : tab)) }
        readonly property string current: ruler.tabs[tabMenu.tab]?.align ?? ""
        sourceComponent: Menu {
            Office.CheckEntry { text: i18nc("@option:radio a tab stop", "Left"); on: tabMenu.current === "LEFT"; onTriggered: tabMenu.align("LEFT") }
            Office.CheckEntry { text: i18nc("@option:radio a tab stop", "Center"); on: tabMenu.current === "CENTER"; onTriggered: tabMenu.align("CENTER") }
            Office.CheckEntry { text: i18nc("@option:radio a tab stop", "Right"); on: tabMenu.current === "RIGHT"; onTriggered: tabMenu.align("RIGHT") }
            Office.CheckEntry { text: i18nc("@option:radio a tab stop", "Decimal"); on: tabMenu.current === "DECIMAL"; onTriggered: tabMenu.align("DECIMAL") }
            MenuSeparator {}
            MenuItem { text: i18nc("@action:inmenu", "Remove Tab Stop"); icon.name: "edit-delete"; onTriggered: ruler.setTabs(ruler.tabs.filter((tab, i) => i !== tabMenu.tab)) }
            MenuItem { text: i18nc("@action:inmenu", "Remove All Tab Stops"); onTriggered: ruler.setTabs([]) }
        }
    }

    Indent {
        objectName: "firstLineIndent"
        below: false
        text: i18n("First line")
        length: (ruler.place.left ?? 0) + (ruler.place.firstLine ?? 0)
        onDropped: (length) => ruler.writer.setParagraph({ ParaFirstLineIndent: length - (ruler.place.left ?? 0) }, i18n("First Line"))
    }
    Indent {
        objectName: "leftIndent"
        text: i18n("Left indent")
        length: ruler.place.left ?? 0
        onDropped: (length) => ruler.writer.setParagraph({ ParaLeftMargin: length }, i18n("Indent"))
    }
    Indent {
        objectName: "rightIndent"
        text: i18n("Right indent")
        fromEnd: true
        length: ruler.place.right ?? 0
        onDropped: (length) => ruler.writer.setParagraph({ ParaRightMargin: length }, i18n("Indent"))
    }
}
