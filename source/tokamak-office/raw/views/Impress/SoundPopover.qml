// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import Office as Office

// The sounds something can come with: none, one of LibreOffice's or a file; each is heard when it is picked.
Office.Popover {
    id: root

    // [{ name, url }]
    property var sounds: []
    // "", an address, or "stop"; null for several that differ.
    property var sound: ""
    // Whether it can go on and on, and whether it does.
    property bool loops: false
    property bool loop: false
    signal picked(string sound)
    signal loopAsked(bool wanted)

    function nameOf(sound) { return Office.SoundNames.of(sound, root.sounds) }
    readonly property var entries: {
        const entries = [{ url: "", name: root.nameOf("") }, { url: "stop", name: root.nameOf("stop") }]
        const own = root.sound && root.sound !== "stop" && !root.sounds.some(one => one.url === root.sound) ? [{ url: root.sound, name: root.nameOf(root.sound) }] : []
        return [...entries, ...own, ...root.sounds.map(one => ({ url: one.url, name: root.nameOf(one.url) }))]
    }
    padding: Kirigami.Units.smallSpacing
    margins: Kirigami.Units.smallSpacing
    onAboutToShow: {
        list.currentIndex = root.entries.findIndex(one => one.url === root.sound)
        list.positionViewAtIndex(Math.max(0, list.currentIndex), ListView.Center)
        list.forceActiveFocus()
    }
    onClosed: player.stop()
    function pick(entry) {
        root.picked(entry.url)
        if (entry.url && entry.url !== "stop") player.play(entry.url)
        else player.stop()
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: Kirigami.Units.smallSpacing
        ListView {
            id: list
            Layout.preferredWidth: Kirigami.Units.gridUnit * 15
            Layout.preferredHeight: Math.min(contentHeight, Kirigami.Units.gridUnit * 16)
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            highlightMoveDuration: 0
            boundsBehavior: Flickable.StopAtBounds
            model: root.entries
            keyNavigationEnabled: true
            Keys.onReturnPressed: if (currentIndex >= 0) root.pick(root.entries[currentIndex])
            Keys.onSpacePressed: if (currentIndex >= 0) root.pick(root.entries[currentIndex])
            ScrollBar.vertical: ScrollBar {}
            Kirigami.WheelHandler { target: list }
            delegate: ItemDelegate {
                required property int index
                required property var modelData
                width: ListView.view.width
                text: modelData.name
                icon.name: modelData.url === "" ? "player-volume-muted" : modelData.url === "stop" ? "media-playback-stop" : "player-volume"
                highlighted: modelData.url === root.sound
                down: pressed || (ListView.isCurrentItem && ListView.view.activeFocus)
                onClicked: {
                    ListView.view.currentIndex = index
                    root.pick(modelData)
                }
            }
        }
        Kirigami.Separator { Layout.fillWidth: true }
        Office.SwitchSetting {
            visible: root.loops && !!root.sound && root.sound !== "stop"
            text: i18n("Again and again until the next sound")
            Layout.leftMargin: Kirigami.Units.largeSpacing
            Layout.rightMargin: Kirigami.Units.largeSpacing
            on: root.loop
            onAsked: (wanted) => root.loopAsked(wanted)
        }
        ToolButton {
            text: i18n("Choose a File…")
            icon.name: "document-open"
            Layout.fillWidth: true
            onClicked: chooser.load().open()
        }
    }

    Office.MenuLoader {
        id: chooser
        sourceComponent: Office.FileChooser {
            title: i18nc("@title:window", "Choose a Sound")
            nameFilters: [i18n("Sounds (%1)", "*.wav *.ogg *.oga *.mp3 *.flac *.aiff *.aif *.au *.mid *.m4a *.opus"), i18n("All files (%1)", "*")]
            onPicked: (files) => root.pick({ url: String(files[0]) })
        }
    }
    // Made the first time something is heard.
    Office.MenuLoader {
        id: player
        function play(url) { player.load().play(url) }
        function stop() { player.item?.stop() }
        source: Qt.resolvedUrl("SoundPlayer.qml")
    }
}
