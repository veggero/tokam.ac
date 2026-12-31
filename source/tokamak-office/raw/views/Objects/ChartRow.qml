// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import org.kde.kirigami as Kirigami
import Office as Office

// The commands of the chart selected.
Office.CommandRow {
    id: row

    Office.ObjectLook { id: look; script: "charts"; active: row.visible }

    Office.CommandMenuButton {
        iconName: Office.ChartTypes.all.find(type => type.id === look.now.Type)?.icon ?? "office-chart-bar"
        labelled: true
        label: i18nc("@action:button the kind of a chart", "Type")
        tip: i18n("What the chart is drawn as")
        popup: Office.GalleryPopover {
            columns: 4
            sections: [{ title: "", entries: Office.ChartTypes.all }]
            current: look.now.Type ?? ""
            picture: Component { Kirigami.Icon { readonly property var entry: parent?.entry ?? null; width: Kirigami.Units.iconSizes.medium; height: width; source: entry?.icon ?? "" } }
            onPicked: (type) => look.set({ Type: type.id }, i18nc("@action:undo", "Type of Chart"))
        }
    }
    Office.CommandButton { property bool shown: look.now.Own ?? false; icon.name: "table"; labelled: true; label: i18nc("@action:button the numbers of a chart", "Data…"); tip: i18n("Change the numbers of the chart"); run: () => Office.Editing.editor.editChart() }
    Office.CommandSeparator {}
    Office.ArrangeButton {}
    Office.AlignButton { property bool shown: Office.Editing.document?.kind !== Office.OfficeDocument.Text }
    Office.WrapButton { property bool shown: Office.Editing.document?.kind === Office.OfficeDocument.Text }
    Office.CommandSeparator {}
    Office.CommandButton { command: "ObjectTitleDescription"; labelled: true; icon.name: "preferences-desktop-accessibility-symbolic"; label: i18nc("@action:button what the picture says for people who do not see it", "Alt Text…") }
    Office.CommandButton { property bool shown: Office.Editing.document?.kind !== Office.OfficeDocument.Text; command: "TransformDialog"; labelled: true; label: i18nc("@action:button", "Position and Size…") }
}
