// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import Office as Office

// Pages or slides as pictures.
Office.FormDialog {
    id: root

    required property Office.OfficeDocument document
    required property Office.DocumentPages pages
    signal exportRequested(string format, int dpi, string range)

    readonly property bool slides: root.document.kind === Office.OfficeDocument.Presentation
    function ask(current) {
        which.current = current
        which.reset()
        root.open()
    }

    lead: leadAction
    title: i18nc("@title:window", "Export Pictures of “%1”", root.document.name)
    preferredWidth: Kirigami.Units.gridUnit * 26

    Kirigami.FormLayout {
        PageChoice {
            id: which
            Kirigami.FormData.label: root.slides ? i18n("Slides:") : i18n("Pages:")
            Kirigami.FormData.labelAlignment: Qt.AlignTop
            slides: root.slides
        }
        Office.JoinedButtons {
            id: format
            readonly property var ids: ["png", "jpg"].concat(root.pages.drawsSvg ? ["svg"] : [])
            readonly property string chosenId: format.ids[format.currentIndex]
            Kirigami.FormData.label: i18n("Format:")
            model: format.ids.map(id => ({ text: id === "jpg" ? "JPEG" : id.toUpperCase() }))
            currentIndex: 0
            onActivated: (index) => format.currentIndex = index
        }
        Office.SettingChoice {
            id: resolution
            property int chosenId: 150
            Kirigami.FormData.label: i18n("Resolution:")
            visible: format.chosenId !== "svg"
            choices: [{ id: 96, text: i18n("96 DPI, for a screen") }, { id: 150, text: i18n("150 DPI") }, { id: 300, text: i18n("300 DPI, for paper") }, { id: 600, text: i18n("600 DPI") }]
            value: resolution.chosenId
            onChosen: (id) => resolution.chosenId = id
        }
    }
    customFooterActions: [
        Kirigami.Action {
            id: leadAction
            text: i18n("Export…")
            icon.name: "image-x-generic"
            enabled: which.valid
            onTriggered: { root.close(); root.exportRequested(format.chosenId, resolution.chosenId, which.range) }
        },
        Kirigami.Action {
            text: i18n("Cancel")
            icon.name: "dialog-cancel"
            onTriggered: root.close()
        }
    ]
}
