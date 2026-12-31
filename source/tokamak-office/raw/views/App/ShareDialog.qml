// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.purpose as Purpose
import Office as Office

// The document handed to another program or device: as it is, or as a PDF
// anybody can open.
Kirigami.Dialog {
    id: root

    required property Office.OfficeDocument document
    required property Office.DocumentPages pages

    readonly property bool asPdf: form.currentIndex === 1
    property string problem: ""

    title: i18nc("@title:window", "Share “%1”", root.document.name)
    parent: Overlay.overlay
    padding: 0
    preferredWidth: Kirigami.Units.gridUnit * 22
    standardButtons: Kirigami.Dialog.Close
    onAboutToShow: { ways.reset(); root.prepare() }

    // A copy as it is now, whatever is saved.
    function prepare() {
        root.problem = ""
        ways.inputData = {}
        const done = (file, error) => {
            root.problem = error
            if (error === "") ways.inputData = { urls: [file], mimeType: root.asPdf ? "application/pdf" : Office.FileFormats.mimeType(root.document.kind) }
        }
        root.pages.make(root.asPdf ? "pdf" : "", done)
    }

    ColumnLayout {
        spacing: 0
        Office.JoinedButtons {
            id: form
            Layout.margins: Kirigami.Units.largeSpacing
            Layout.alignment: Qt.AlignHCenter
            model: [{ text: i18n("The Document") }, { text: i18n("A PDF of It") }]
            currentIndex: 0
            onActivated: (index) => { form.currentIndex = index; ways.reset(); root.prepare() }
        }
        Kirigami.Separator { Layout.fillWidth: true }
        BusyIndicator {
            Layout.alignment: Qt.AlignHCenter
            Layout.margins: Kirigami.Units.gridUnit
            visible: root.pages.busy
            running: visible
        }
        Label {
            Layout.fillWidth: true
            Layout.margins: Kirigami.Units.largeSpacing
            visible: root.problem !== ""
            text: root.problem
            wrapMode: Text.Wrap
        }
        Purpose.AlternativesView {
            id: ways
            Layout.fillWidth: true
            Layout.preferredHeight: Math.max(Kirigami.Units.gridUnit * 8, Math.min(implicitHeight, Kirigami.Units.gridUnit * 18))
            visible: !root.pages.busy && root.problem === ""
            clip: true
            pluginType: "Export"
            delegate: ItemDelegate {
                required property int index
                required property var model
                width: ListView.view.width
                text: model.display
                icon.name: model.iconName
                onClicked: ways.createJob(index)
            }
            onFinished: (output, error, message) => {
                if (error === 0) root.close()
                else if (error !== 1) root.problem = message
            }
        }
    }
}
