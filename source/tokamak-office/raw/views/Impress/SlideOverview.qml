// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import org.kde.kirigami as Kirigami
import Office as Office

// All the slides at once, to put them in order.
FocusScope {
    id: root

    required property Office.Slides slides
    signal entered()

    Pane { anchors.fill: parent; Kirigami.Theme.colorSet: Kirigami.Theme.View; Kirigami.Theme.inherit: false }
    ScrollView {
        id: scroller
        anchors.fill: parent
        ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
        // As in SlideList: told from how it would be without.
        ScrollBar.vertical.policy: {
            const across = grid.acrossOf(scroller.width)
            return Math.ceil(root.slides.count / across) * grid.heightOf(Math.floor((scroller.width - grid.leftMargin * 2) / across)) + grid.topMargin * 2 > scroller.height ? ScrollBar.AlwaysOn : ScrollBar.AlwaysOff
        }

        GridView {
            id: grid
            objectName: "slideOverview"
            function acrossOf(width) { return Math.max(1, Math.floor((width - leftMargin * 2) / (Kirigami.Units.gridUnit * 14))) }
            // Around a picture with its number and its name, the same on all sides.
            readonly property int tilePadding: Math.round(Kirigami.Units.smallSpacing * 1.5)
            FontMetrics { id: metrics; font: Kirigami.Theme.defaultFont }
            function heightOf(width) {
                const around = (Kirigami.Units.smallSpacing + grid.tilePadding) * 2
                return Math.round((width - around) / root.slides.ratio) + Kirigami.Units.smallSpacing + Math.ceil(metrics.height) + around
            }
            readonly property int across: grid.acrossOf(width)
            model: root.slides.count
            clip: true
            focus: true
            activeFocusOnTab: true
            leftMargin: Kirigami.Units.largeSpacing
            rightMargin: Kirigami.Units.largeSpacing
            topMargin: Kirigami.Units.largeSpacing
            bottomMargin: Kirigami.Units.largeSpacing
            cellWidth: Math.floor((width - leftMargin - rightMargin) / across)
            cellHeight: grid.heightOf(cellWidth)
            currentIndex: root.slides.current
            onCurrentIndexChanged: positionViewAtIndex(currentIndex, GridView.Contain)
            highlightFollowsCurrentItem: false
            Accessible.role: Accessible.List
            Accessible.name: i18n("Slides")
            Keys.forwardTo: [keys]
            Keys.onShortcutOverride: (event) => event.accepted = keys.edits(event)

            delegate: Item {
                id: cell
                required property int index
                readonly property var slide: root.slides.all[cell.index] ?? ({})
                width: grid.cellWidth
                height: grid.cellHeight
                ItemDelegate {
                    id: tile
                    readonly property color ink: tile.highlighted ? Kirigami.Theme.highlightedTextColor : Kirigami.Theme.textColor
                    anchors.fill: parent
                    anchors.margins: Kirigami.Units.smallSpacing
                    leftInset: 0
                    rightInset: 0
                    topInset: 0
                    bottomInset: 0
                    leftPadding: grid.tilePadding
                    rightPadding: grid.tilePadding
                    topPadding: grid.tilePadding
                    bottomPadding: grid.tilePadding
                    highlighted: root.slides.picked.includes(cell.index)
                    text: cell.slide.title || cell.slide.name || ""
                    Accessible.name: i18nc("the number of a slide and its title", "%1 %2", cell.index + 1, tile.text)
                    contentItem: Item {
                        Office.SlidePicture {
                            id: picture
                            width: parent.width
                            height: Math.round(width / root.slides.ratio)
                            document: root.slides.document
                            part: cell.index
                            opacity: cell.slide.hidden ? 0.5 : 1
                        }
                        Row {
                            anchors.top: picture.bottom
                            anchors.topMargin: Kirigami.Units.smallSpacing
                            width: parent.width
                            spacing: Kirigami.Units.smallSpacing
                            Label { id: number; text: cell.index + 1; color: tile.ink; opacity: tile.highlighted ? 1 : 0.7 }
                            Kirigami.Icon { id: mark; visible: cell.slide.hidden ?? false; source: "view-hidden"; color: tile.ink; width: Kirigami.Units.iconSizes.small; height: width; anchors.verticalCenter: parent.verticalCenter }
                            Label { text: tile.text; color: tile.ink; elide: Text.ElideRight; width: parent.width - number.width - (mark.visible ? mark.width + parent.spacing : 0) - parent.spacing }
                        }
                    }
                    TapHandler {
                        gesturePolicy: TapHandler.DragThreshold
                        onTapped: { root.slides.pick(cell.index, point.modifiers); grid.forceActiveFocus() }
                        onDoubleTapped: root.entered()
                    }
                    TapHandler {
                        acceptedButtons: Qt.RightButton
                        onTapped: { if (!tile.highlighted) root.slides.pick(cell.index); menu.load().popup() }
                    }
                    DragHandler {
                        target: null
                        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad | PointerDevice.Stylus
                        onActiveChanged: active ? drag.begin(cell.index) : drag.end()
                        onCentroidChanged: if (active) drag.move(tile.mapToItem(grid, centroid.position))
                    }
                }
            }
            Office.SlideDrag { id: drag; slides: root.slides; view: grid; across: true }
        }
    }
    Office.SlideKeys {
        id: keys
        slides: root.slides
        view: grid
        across: grid.across
        onMenuAsked: menu.load().popup(grid.currentItem, grid.currentItem.width / 2, grid.currentItem.height / 2)
        onRenameAsked: rename.ask()
        onEntered: root.entered()
    }
    Office.MenuLoader {
        id: menu
        sourceComponent: Office.SlideMenu { slides: root.slides; onRenameAsked: rename.ask() }
    }
    Office.SlideRename { id: rename; slides: root.slides }
}
