// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import Office as Office

// The custom shows: some of the slides, in an order of their own. What is changed is so at once.
Kirigami.Dialog {
    id: dialog

    required property Item presenter
    readonly property var shows: dialog.presenter.customShows
    property string current: ""
    readonly property var show: dialog.shows.find(s => s.name === dialog.current) ?? null
    onShowsChanged: if (!dialog.show) dialog.current = dialog.shows[0]?.name ?? ""

    parent: Overlay.overlay
    title: i18nc("@title:window", "Custom Shows")
    preferredWidth: Kirigami.Units.gridUnit * 50
    preferredHeight: Kirigami.Units.gridUnit * 28
    padding: Kirigami.Units.largeSpacing
    standardButtons: Kirigami.Dialog.Close
    customFooterActions: Kirigami.Action {
        text: i18n("Present")
        icon.name: "media-playback-start"
        enabled: !!dialog.show && dialog.show.slides.length > 0
        onTriggered: {
            dialog.close()
            dialog.presenter.start({ custom: dialog.current })
        }
    }
    onOpened: thumbs.load()

    function freeName() {
        for (let n = 1; ; ++n) {
            const name = i18nc("@info the name of a new custom show", "Show %1", n)
            if (!dialog.shows.some(s => s.name === name)) return name
        }
    }
    function add() {
        const name = dialog.freeName()
        dialog.presenter.setCustomShow("", name, [dialog.presenter.document.part])
        dialog.current = name
        nameField.forceActiveFocus()
    }
    function put(slides) { dialog.presenter.setCustomShow(dialog.current, dialog.current, slides) }
    function rename(name) {
        if (name === "" || name === dialog.current || dialog.shows.some(s => s.name === name)) return
        const was = dialog.current
        dialog.current = name
        dialog.presenter.setCustomShow(was, name, dialog.shows.find(s => s.name === was)?.slides ?? [])
    }

    Office.ShowDeck {
        id: thumbs
        document: dialog.visible ? dialog.presenter.document : null
        room: Qt.size(Math.round(Kirigami.Units.gridUnit * 6 * Screen.devicePixelRatio), Math.round(Kirigami.Units.gridUnit * 6 * Screen.devicePixelRatio))
    }

    component Name: Label { font.weight: Font.Medium; elide: Text.ElideRight; Layout.fillWidth: true }
    // A slide in either of the lists.
    component SlideEntry: ItemDelegate {
        id: entry
        required property int index
        property int slide
        property string does
        property string doesIcon
        signal acted()
        readonly property var about: thumbs.slides[entry.slide] ?? ({})
        width: ListView.view.width
        Accessible.name: i18nc("@info a slide's number and title", "Slide %1, %2", entry.slide + 1, entry.about.title || entry.about.name)
        contentItem: RowLayout {
            spacing: Kirigami.Units.smallSpacing * 2
            Label { text: entry.slide + 1; horizontalAlignment: Text.AlignRight; Layout.preferredWidth: Kirigami.Units.gridUnit * 1.4; opacity: 0.7 }
            Rectangle {
                Layout.preferredWidth: Kirigami.Units.gridUnit * 5
                Layout.preferredHeight: Math.round(width / thumbs.aspect)
                color: "white"
                Office.SlideCanvas { anchors.fill: parent; play: Office.SlidePlay { deck: thumbs.ready ? thumbs : null; index: entry.slide } }
                Rectangle { anchors.fill: parent; color: "transparent"; border.width: 1; border.color: Qt.alpha(Kirigami.Theme.textColor, 0.25) }
            }
            Label { text: entry.about.title || entry.about.name || ""; elide: Text.ElideRight; Layout.fillWidth: true }
            Office.TipToolButton { icon.name: entry.doesIcon; text: entry.does; display: AbstractButton.IconOnly; onClicked: entry.acted() }
        }
    }

    RowLayout {
        spacing: Kirigami.Units.largeSpacing

        ColumnLayout {
            Layout.preferredWidth: Kirigami.Units.gridUnit * 11
            Layout.maximumWidth: Kirigami.Units.gridUnit * 11
            Layout.fillHeight: true
            spacing: Kirigami.Units.smallSpacing
            RowLayout {
                Name { text: i18n("Shows") }
                Office.TipToolButton { icon.name: "list-add"; text: i18n("New Show"); display: AbstractButton.IconOnly; onClicked: dialog.add() }
                Office.TipToolButton { icon.name: "list-remove"; text: i18n("Delete Show"); display: AbstractButton.IconOnly; enabled: !!dialog.show; onClicked: dialog.presenter.setCustomShow(dialog.current, "", null) }
            }
            ScrollView {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Component.onCompleted: background.visible = true
                ListView {
                    model: dialog.shows
                    clip: true
                    currentIndex: dialog.shows.findIndex(s => s.name === dialog.current)
                    delegate: ItemDelegate {
                        required property var modelData
                        width: ListView.view.width
                        text: modelData.name
                        icon.name: "view-media-playlist"
                        highlighted: modelData.name === dialog.current
                        onClicked: dialog.current = modelData.name
                    }
                }
            }
        }

        ColumnLayout {
            Layout.preferredWidth: 1
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: Kirigami.Units.smallSpacing
            TextField {
                id: nameField
                Layout.fillWidth: true
                enabled: !!dialog.show
                text: dialog.current
                placeholderText: i18n("Name of the show")
                Accessible.name: placeholderText
                onEditingFinished: dialog.rename(text.trim())
            }
            ScrollView {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Component.onCompleted: background.visible = true
                ListView {
                    id: picked
                    clip: true
                    model: dialog.show?.slides ?? []
                    property int dragged: -1
                    delegate: SlideEntry {
                        id: one
                        required property int modelData
                        slide: modelData
                        does: i18n("Leave Out")
                        doesIcon: "list-remove"
                        onActed: dialog.put(dialog.show.slides.filter((s, i) => i !== one.index))
                        down: false
                        z: grip.active ? 1 : 0
                        opacity: grip.active ? 0.8 : 1
                        transform: Translate { y: grip.active ? grip.activeTranslation.y : 0 }
                        Keys.onPressed: (event) => {
                            if (!(event.modifiers & Qt.AltModifier) || event.key !== Qt.Key_Up && event.key !== Qt.Key_Down) return
                            event.accepted = true
                            picked.move(one.index, one.index + (event.key === Qt.Key_Up ? -1 : 1))
                        }
                        // Dragged up or down to its place.
                        DragHandler {
                            id: grip
                            target: null
                            xAxis.enabled: false
                            // The row is a button in a list: both would keep the press.
                            grabPermissions: PointerHandler.CanTakeOverFromAnything
                            cursorShape: Qt.ClosedHandCursor
                            property real by: 0
                            onActiveTranslationChanged: if (active) by = activeTranslation.y
                            onActiveChanged: if (!active) picked.move(one.index, one.index + Math.round(by / one.height))
                        }
                    }
                    function move(from, to) {
                        const slides = Array.from(dialog.show.slides)
                        to = Math.max(0, Math.min(slides.length - 1, to))
                        if (to === from) return
                        slides.splice(to, 0, ...slides.splice(from, 1))
                        dialog.put(slides)
                    }
                    Kirigami.PlaceholderMessage {
                        anchors.centerIn: parent
                        width: parent.width - Kirigami.Units.gridUnit * 2
                        visible: picked.count === 0
                        text: dialog.show ? i18n("Add slides from the list beside") : i18n("A custom show has some of the slides, in the order you want")
                        helpfulAction: Kirigami.Action { enabled: !dialog.show; icon.name: "list-add"; text: i18n("New Show"); onTriggered: dialog.add() }
                    }
                }
            }
        }

        ColumnLayout {
            Layout.preferredWidth: 1
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: Kirigami.Units.smallSpacing
            Name { text: i18n("All slides"); Layout.preferredHeight: nameField.height; verticalAlignment: Text.AlignVCenter }
            ScrollView {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Component.onCompleted: background.visible = true
                ListView {
                    model: thumbs.slides.length
                    clip: true
                    delegate: SlideEntry {
                        id: any
                        slide: index
                        enabled: !!dialog.show
                        does: i18n("Add")
                        doesIcon: "list-add"
                        onActed: dialog.put([...dialog.show.slides, any.index])
                        onDoubleClicked: any.acted()
                    }
                }
            }
        }
    }
}
