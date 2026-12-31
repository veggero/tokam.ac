// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import Office as Office

// The earlier versions of a document, newest first: one kept by each save,
// and those kept under a name from here. Restoring one puts it in the
// document's place unsaved, the file as it was until saved over.
Kirigami.Dialog {
    id: root

    // The open document, for keeping it as it is now; null for versions of a file not open here.
    property Office.OfficeDocument document: null
    required property url file
    signal restoreRequested(url version)
    signal copyRequested(url version, string name)

    readonly property string name: root.document ? root.document.name : decodeURIComponent(String(root.file).split("/").pop()).replace(/\.[^.]*$/, "")

    parent: Overlay.overlay
    title: i18n("Versions of “%1”", root.name)
    preferredWidth: Kirigami.Units.gridUnit * 30
    standardButtons: Kirigami.Dialog.NoButton
    padding: 0

    // [{ file, when, name, size }], read again as the dialog opens and after each change.
    property var versions: []
    function refresh() { root.versions = Office.DocumentVersions.versionsOf(root.file) }
    onOpened: { nameField.text = ""; root.refresh() }

    // "Today 14:32", "Yesterday 09:05", or the date with the time; with the
    // seconds when another version was kept in the same minute.
    function whenText(ms) {
        const at = new Date(ms), today = new Date()
        const minute = Math.floor(ms / 60000)
        const seconds = root.versions.some(v => v.when !== ms && Math.floor(v.when / 60000) === minute)
        const days = Math.round((new Date(today.getFullYear(), today.getMonth(), today.getDate())
                                 - new Date(at.getFullYear(), at.getMonth(), at.getDate())) / 86400000)
        const format = Qt.locale().timeFormat(Locale.ShortFormat)
        const time = at.toLocaleTimeString(Qt.locale(), seconds ? format.replace("mm", "mm:ss") : format)
        if (days === 0) return i18nc("a version's time, today", "Today %1", time)
        if (days === 1) return i18nc("a version's time, yesterday", "Yesterday %1", time)
        return at.toLocaleDateString(Qt.locale(), Locale.ShortFormat) + " " + time
    }

    function restore(version) {
        root.close()
        root.restoreRequested(version.file)
        if (root.document)
            Office.AppNotifier.post(Office.AppNotifier.Info, i18n("Restored the version of %1", root.whenText(version.when)),
                                    i18n("Save to keep it. The document's file is as it is until then."), [], root.document)
    }
    function keep() {
        const name = nameField.text
        nameField.text = ""
        Office.DocumentVersions.keep(root.document, root.file, name, (error) => {
            if (error) Office.AppNotifier.post(Office.AppNotifier.Error, i18n("Could not keep a version"), error, [], root.document)
            root.refresh()
        })
    }

    ColumnLayout {
        spacing: 0

        ListView {
            id: list
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.preferredHeight: Kirigami.Units.gridUnit * 20
            clip: true
            model: root.versions
            ScrollBar.vertical: ScrollBar {}
            Kirigami.WheelHandler { target: list }

            delegate: ItemDelegate {
                id: row
                required property var modelData
                required property int index
                objectName: "version" + index
                width: ListView.view.width
                onDoubleClicked: root.restore(row.modelData)
                contentItem: RowLayout {
                    spacing: Kirigami.Units.largeSpacing
                    Office.DocumentPictureFrame {
                        Layout.preferredWidth: Kirigami.Units.gridUnit * 3.4
                        Layout.preferredHeight: Kirigami.Units.gridUnit * 2.6
                        file: row.modelData.file
                        kind: Office.FileFormats.kindOf(row.modelData.file)
                    }
                    ColumnLayout {
                        spacing: 0
                        Layout.fillWidth: true
                        Label {
                            Layout.fillWidth: true
                            text: row.modelData.name !== "" ? row.modelData.name : root.whenText(row.modelData.when)
                            objectName: "versionTitle"
                            // A name as it was typed: "<b>" and "&amp;" in it are not markup.
                            textFormat: Text.PlainText
                            font.bold: row.modelData.name !== ""
                            elide: Text.ElideRight
                        }
                        Label {
                            Layout.fillWidth: true
                            text: row.modelData.name !== "" ? root.whenText(row.modelData.when)
                                                            : i18nc("a version a save kept", "Before a save")
                            font: Kirigami.Theme.smallFont
                            opacity: 0.7
                            elide: Text.ElideRight
                        }
                    }
                    Button {
                        text: i18n("Restore")
                        icon.name: "document-revert"
                        onClicked: root.restore(row.modelData)
                    }
                    Office.TipToolButton {
                        icon.name: "document-open"
                        text: i18n("Open as a Copy")
                        display: AbstractButton.IconOnly
                        onClicked: { root.close(); root.copyRequested(row.modelData.file, root.name) }
                    }
                    Office.TipToolButton {
                        icon.name: "edit-delete"
                        text: i18n("Delete This Version")
                        display: AbstractButton.IconOnly
                        onClicked: { Office.DocumentVersions.remove(row.modelData.file); root.refresh() }
                    }
                }
            }

            Kirigami.PlaceholderMessage {
                anchors.centerIn: parent
                width: parent.width - Kirigami.Units.gridUnit * 4
                visible: list.count === 0
                icon.name: "view-history"
                text: i18n("No earlier versions yet")
                explanation: root.document ? i18n("Each save keeps the document as it was before it here. You can also keep the document as it is now, under a name.")
                                           : i18n("Each save keeps the document as it was before it here.")
            }
        }

        Kirigami.Separator { Layout.fillWidth: true; visible: !!root.document }

        RowLayout {
            visible: !!root.document
            Layout.fillWidth: true
            Layout.margins: Kirigami.Units.smallSpacing
            spacing: Kirigami.Units.smallSpacing
            TextField {
                id: nameField
                Layout.fillWidth: true
                placeholderText: i18n("Name for the document as it is now")
                onAccepted: if (Office.DocumentVersions.nameFor(text) !== "") root.keep()
            }
            Button {
                objectName: "keepVersion"
                text: i18n("Keep as a Version")
                icon.name: "bookmark-new"
                enabled: Office.DocumentVersions.nameFor(nameField.text) !== ""
                onClicked: root.keep()
            }
        }
    }
}
