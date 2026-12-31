// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import Office as Office

// What the one who presents sees: the slide that is up, what the next click brings, the notes and the time.
Page {
    id: root

    required property Item presenter
    readonly property Office.SlideShow show: root.presenter.show
    readonly property Office.ShowTools tools: root.presenter.tools
    readonly property Office.SlidePlay play: root.show.play
    readonly property bool narrow: root.width < Kirigami.Units.gridUnit * 44

    padding: 0
    Keys.onPressed: (event) => event.accepted = root.presenter.key(event)

    // What the next click brings: this slide a step on, or the one after it.
    readonly property bool stepsOn: root.play.step < root.play.steps
    Office.SlidePlay {
        id: coming
        deck: root.presenter.deck
        index: root.stepsOn ? root.show.index : root.show.following
        step: root.stepsOn ? root.play.step + 1 : 0
        // A slide drawn anew has its steps counted anew.
        onSlideChanged: step = Qt.binding(() => root.stepsOn ? root.play.step + 1 : 0)
    }

    component Tool: Office.ToggleButton {
        property string keyAction
        display: AbstractButton.IconOnly
        ToolTip.text: keyAction ? Office.Keymap.tip(text, keyAction) : text
    }

    header: ToolBar {
        contentItem: RowLayout {
            spacing: Kirigami.Units.largeSpacing
            Label {
                text: root.show.index < 0 ? "" : i18nc("@info", "Slide %1 of %2", root.show.index + 1, root.presenter.deck.slides.length)
                font.weight: Font.Bold
            }
            Office.MutedLabel {
                visible: root.play.steps > 0 && !root.narrow
                text: i18nc("@info the effects of a slide that a click starts", "Step %1 of %2", Math.max(0, root.play.step), root.play.steps)
            }
            Item { Layout.fillWidth: true }
            Kirigami.Heading {
                level: 2
                text: Office.ShowTime.of(root.show.elapsed)
                color: root.show.paused ? Kirigami.Theme.neutralTextColor : Kirigami.Theme.textColor
                font.features: { "tnum": 1 }
                Accessible.name: i18n("Time since the show started")
            }
            Tool { text: root.show.paused ? i18n("Go On") : i18n("Pause"); icon.name: root.show.paused ? "media-playback-start" : "media-playback-pause"; keyAction: "show.pause"; onClicked: root.show.paused = !root.show.paused }
            Tool { text: i18n("Start the Time Over"); icon.name: "chronometer-reset"; onClicked: root.show.resetTimer() }
            Item { Layout.fillWidth: true }
            Label {
                text: clock.text
                font.features: { "tnum": 1 }
                Timer {
                    id: clock
                    property string text
                    interval: 1000
                    repeat: true
                    running: true
                    triggeredOnStart: true
                    onTriggered: clock.text = new Date().toLocaleTimeString(Qt.locale(), Locale.ShortFormat)
                }
            }
            Tool { text: i18n("Swap Displays"); icon.name: "exchange-positions"; keyAction: "show.swap"; onClicked: root.presenter.swapped = !root.presenter.swapped }
            Button { text: i18n("End Show"); icon.name: "window-close"; onClicked: root.show.end() }
        }
    }

    footer: ToolBar {
        contentItem: RowLayout {
            spacing: Kirigami.Units.smallSpacing
            ToolButton { text: i18n("Previous"); icon.name: "go-previous"; onClicked: root.show.previous() }
            ToolButton { text: i18n("Next"); icon.name: "go-next"; onClicked: root.show.next() }
            Kirigami.Separator { Layout.fillHeight: true; Layout.margins: Kirigami.Units.smallSpacing }
            Tool { text: i18n("All Slides"); icon.name: "view-grid"; keyAction: "show.list"; display: root.narrow ? AbstractButton.IconOnly : AbstractButton.TextBesideIcon; on: root.presenter.listing; onClicked: root.presenter.listing = !root.presenter.listing }
            Label { visible: root.presenter.typed !== ""; text: i18nc("@info %1 the number of a slide", "Slide %1", root.presenter.typed); font.weight: Font.Bold }
            Item { Layout.fillWidth: true }
            Tool { text: i18n("Laser Pointer"); icon.name: "crosshairs"; keyAction: "show.laser"; on: root.tools.tool === "laser"; onClicked: root.tools.pick("laser") }
            Tool { text: i18n("Pen"); icon.name: "draw-freehand"; keyAction: "show.pen"; on: root.tools.tool === "pen"; onClicked: root.tools.pick("pen") }
            Tool { text: i18n("Eraser"); icon.name: "draw-eraser"; keyAction: "show.eraser"; on: root.tools.tool === "eraser"; onClicked: root.tools.pick("eraser") }
            Repeater {
                model: Office.PenColors.all
                Tool {
                    id: swatch
                    required property var modelData
                    visible: root.tools.tool === "pen"
                    text: modelData.name
                    on: Qt.colorEqual(root.tools.color, modelData.color)
                    onClicked: root.presenter.kept.penColor = modelData.color
                    contentItem: Item {
                        implicitWidth: Kirigami.Units.iconSizes.smallMedium
                        implicitHeight: implicitWidth
                        Rectangle { anchors.centerIn: parent; width: Kirigami.Units.gridUnit * 0.8; height: width; radius: width / 2; color: swatch.modelData.color; border.color: Qt.alpha(Kirigami.Theme.textColor, 0.3) }
                    }
                }
            }
            Tool { text: i18n("Erase All Drawings"); icon.name: "edit-clear-all"; keyAction: "show.clear"; enabled: root.tools.here.length > 0; onClicked: root.tools.clear() }
            Item { Layout.fillWidth: true }
            Tool { text: i18n("Black Screen"); icon.name: "video-display"; keyAction: "show.black"; display: root.narrow ? AbstractButton.IconOnly : AbstractButton.TextBesideIcon; on: root.show.blank.a > 0; onClicked: root.show.blank.a > 0 ? root.show.blank = "transparent" : root.presenter.blank("black") }
        }
    }

    // Beside each other, or one above the other in a narrow window.
    GridLayout {
        anchors.fill: parent
        visible: !root.presenter.listing
        columns: root.narrow ? 1 : 3
        columnSpacing: 0
        rowSpacing: 0

        // A slide, drawn as it is on the screen.
        component Framed: Rectangle {
            id: frame
            default property alias slide: inside.data
            // The line around it is besides the slide.
            readonly property real aspect: root.presenter.deck.aspect
            implicitHeight: Math.round((frame.width - 2) / frame.aspect) + 2
            color: "black"
            border.color: Qt.alpha(Kirigami.Theme.textColor, 0.25)
            Item { id: inside; anchors.fill: parent; anchors.margins: 1 }
        }

        Pane {
            id: now
            Kirigami.Theme.colorSet: Kirigami.Theme.View
            Kirigami.Theme.inherit: false
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.preferredWidth: 1
            Layout.preferredHeight: 3
            Item {
                anchors.fill: parent
                Framed {
                    readonly property real margin: Kirigami.Units.gridUnit * 2
                    x: Math.round((parent.width - width) / 2)
                    y: Math.round((parent.height - height) / 2)
                    width: Math.round(Math.min(now.width - margin, (now.height - margin - 2) * aspect + 2))
                    Office.ShowSurface { id: surface; anchors.fill: parent; focus: true; presenter: root.presenter }
                }
            }
        }
        Kirigami.Separator { Layout.fillWidth: root.narrow; Layout.fillHeight: !root.narrow }
        GridLayout {
            id: side
            Layout.fillWidth: root.narrow
            Layout.fillHeight: true
            Layout.preferredWidth: root.narrow ? -1 : Math.round(root.width * 0.34)
            Layout.preferredHeight: 2
            columns: root.narrow ? 3 : 1
            columnSpacing: 0
            rowSpacing: 0

            ColumnLayout {
                Layout.fillWidth: !root.narrow
                Layout.preferredWidth: root.narrow ? Math.round(root.width * 0.36) : -1
                Layout.alignment: Qt.AlignTop
                spacing: 0
                Kirigami.ListSectionHeader { text: root.stepsOn ? i18n("Next step") : i18n("Next slide"); Layout.fillWidth: true }
                Framed {
                    Layout.fillWidth: true
                    Layout.margins: Office.SettingStyle.panelMargin
                    Layout.topMargin: 0
                    Office.SlideCanvas { anchors.fill: parent; play: coming; visible: coming.index >= 0 }
                    Label {
                        visible: coming.index < 0
                        anchors.centerIn: parent
                        color: "white"
                        text: i18n("End of the slide show")
                    }
                }
            }
            Kirigami.Separator { Layout.fillWidth: !root.narrow; Layout.fillHeight: root.narrow }
            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredWidth: 1
                spacing: 0
                Kirigami.ListSectionHeader {
                    text: i18n("Notes")
                    Layout.fillWidth: true
                    Office.MiniButton { icon.name: "format-font-size-less"; tip: i18n("Smaller Text"); enabled: root.presenter.kept.notesSize > 0.8; onClicked: root.presenter.kept.notesSize = Math.round((root.presenter.kept.notesSize - 0.2) * 10) / 10 }
                    Office.MiniButton { icon.name: "format-font-size-more"; tip: i18n("Larger Text"); enabled: root.presenter.kept.notesSize < 5; onClicked: root.presenter.kept.notesSize = Math.round((root.presenter.kept.notesSize + 0.2) * 10) / 10 }
                }
                ScrollView {
                    id: notes
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    contentWidth: availableWidth
                    leftPadding: Office.SettingStyle.panelMargin
                    rightPadding: Office.SettingStyle.panelMargin
                    Label {
                        width: notes.availableWidth
                        text: root.play.notes.join("\n") || i18n("No notes on this slide")
                        opacity: root.play.notes.length ? 1 : 0.6
                        font.pointSize: Kirigami.Theme.defaultFont.pointSize * (root.play.notes.length ? root.presenter.kept.notesSize : 1)
                        wrapMode: Text.Wrap
                        lineHeight: 1.15
                    }
                }
            }
        }
    }
    Loader {
        anchors.fill: parent
        active: root.presenter.listing
        sourceComponent: Office.ShowSlides { presenter: root.presenter }
        onLoaded: item.forceActiveFocus()
        onActiveChanged: if (!active) surface.forceActiveFocus()
    }
}
