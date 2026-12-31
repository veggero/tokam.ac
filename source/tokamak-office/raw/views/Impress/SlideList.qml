// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import org.kde.kirigami as Kirigami
import Office as Office

// The slides one under the other, at the left of the one edited; the masters while those are.
FocusScope {
    id: root

    required property Office.Slides slides
    // How a click or a key asks for the slide itself.
    signal entered()

    // The pictures are lower beside a scroll bar, and might then do without it: whether there is one is
    // told from what they would be without, or it would come and go for ever.
    ItemDelegate { id: measure; visible: false }
    readonly property real pictureEdge: Kirigami.Units.gridUnit + Kirigami.Units.smallSpacing * 1.5
    readonly property real tallest: (Math.round((scroller.width - measure.leftPadding - measure.rightPadding - root.pictureEdge) / root.slides.ratio)
        + Kirigami.Units.smallSpacing + measure.topPadding + measure.bottomPadding) * root.slides.count + list.topMargin + list.bottomMargin

    ScrollView {
        id: scroller
        anchors.fill: parent
        ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
        ScrollBar.vertical.policy: root.tallest > scroller.height ? ScrollBar.AlwaysOn : ScrollBar.AlwaysOff

        ListView {
            id: list
            objectName: "slideList"
            model: root.slides.count
            clip: true
            focus: true
            activeFocusOnTab: true
            topMargin: Kirigami.Units.smallSpacing
            bottomMargin: Kirigami.Units.smallSpacing
            currentIndex: root.slides.current
            onCurrentIndexChanged: positionViewAtIndex(currentIndex, ListView.Contain)
            highlightFollowsCurrentItem: false
            Accessible.role: Accessible.List
            Accessible.name: root.slides.masters ? i18n("Masters") : i18n("Slides")
            Keys.forwardTo: [keys]
            Keys.onShortcutOverride: (event) => event.accepted = keys.edits(event)

            delegate: ItemDelegate {
                id: row
                required property int index
                readonly property var slide: root.slides.all[row.index] ?? ({})
                readonly property color ink: row.highlighted ? Kirigami.Theme.highlightedTextColor : Kirigami.Theme.textColor
                width: ListView.view.width
                highlighted: root.slides.picked.includes(row.index)
                text: row.slide.title || row.slide.name || ""
                Accessible.name: i18nc("the number of a slide and its title", "%1 %2", row.index + 1, row.text)
                contentItem: Item {
                    implicitHeight: picture.height + Kirigami.Units.smallSpacing
                    Column {
                        id: number
                        y: Kirigami.Units.smallSpacing
                        width: Kirigami.Units.gridUnit
                        spacing: Kirigami.Units.smallSpacing
                        Label {
                            width: parent.width
                            text: row.index + 1
                            font.pointSize: Kirigami.Theme.smallFont.pointSize
                            font.bold: row.highlighted
                            color: row.ink
                            opacity: row.highlighted ? 1 : 0.7
                            horizontalAlignment: Text.AlignRight
                        }
                        Kirigami.Icon {
                            visible: row.slide.hidden ?? false
                            anchors.right: parent.right
                            width: Kirigami.Units.iconSizes.small
                            height: width
                            source: "view-hidden"
                            color: row.ink
                        }
                    }
                    Office.SlidePicture {
                        id: picture
                        anchors.left: parent.left
                        anchors.leftMargin: root.pictureEdge
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        height: Math.round(width / root.slides.ratio)
                        document: root.slides.document
                        part: row.index
                        opacity: row.slide.hidden ? 0.5 : 1
                    }
                }
                TapHandler {
                    gesturePolicy: TapHandler.DragThreshold
                    onTapped: { root.slides.pick(row.index, point.modifiers); list.forceActiveFocus() }
                    onDoubleTapped: root.entered()
                }
                TapHandler {
                    acceptedButtons: Qt.RightButton
                    onTapped: {
                        if (!row.highlighted) root.slides.pick(row.index)
                        menu.load().popup()
                    }
                }
                DragHandler {
                    target: null
                    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad | PointerDevice.Stylus
                    onActiveChanged: active ? drag.begin(row.index) : drag.end()
                    onCentroidChanged: if (active) drag.move(row.mapToItem(list, centroid.position))
                }
                ToolTip.text: row.text
                ToolTip.visible: row.hovered && row.text !== "" && !drag.dragging
                ToolTip.delay: Kirigami.Units.toolTipDelay
            }
            Office.SlideDrag { id: drag; slides: root.slides; view: list }
            TapHandler {
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onTapped: (point, button) => {
                    list.forceActiveFocus()
                    if (button === Qt.RightButton && !menu.shown) menu.load().popup()
                }
            }
        }
    }

    Office.SlideKeys {
        id: keys
        slides: root.slides
        view: list
        onMenuAsked: menu.load().popup(list.currentItem, list.currentItem.width / 2, list.currentItem.height / 2)
        onRenameAsked: rename.ask()
        onEntered: root.entered()
    }
    Office.MenuLoader {
        id: menu
        sourceComponent: Office.SlideMenu { slides: root.slides; onRenameAsked: rename.ask() }
    }
    Office.SlideRename { id: rename; slides: root.slides }
}
