// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Controls
import QtQml.Models
import org.kde.kirigami as Kirigami
import Office as Office

// LibreOffice's own dialogs of a document, over it, each as what it is.
Item {
    id: root

    property Office.OfficeDocument document: Office.Editing.document
    property Office.DocumentView view: Office.Editing.view
    property alias windows: model

    Office.DialogModel { id: model; document: root.document }

    Instantiator {
        model: model
        delegate: DelegateChooser {
            role: "kind"
            DelegateChoice { roleValue: Office.DialogWindow.Dialog; Office.OfficeDialog { transientParent: root.windowUnder(dialog) } }
            DelegateChoice { roleValue: Office.DialogWindow.Picture; Office.OfficePicture { transientParent: root.windowUnder(dialog) } }
            DelegateChoice { roleValue: Office.DialogWindow.Question; Office.OfficeQuestion { about: model.under(dialog)?.title ?? ""; parent: root.windowUnder(dialog)?.Overlay?.overlay ?? null } }
            DelegateChoice {
                roleValue: Office.DialogWindow.Popup
                Office.OfficePopup {
                    parent: by ?? root
                    readonly property rect at: root.placeOf(dialog)
                    x: command ? command.width : by ? 0 : at.x
                    y: command ? -topPadding : by ? by.height : at.y
                }
            }
            DelegateChoice { roleValue: Office.DialogWindow.Menu; Office.OfficeMenu { parent: root.windowUnder(dialog)?.contentItem ?? root } }
        }
    }

    Office.DocumentFiles { document: root.document }
    Office.ColorAnswer { dialogs: model; transientParent: root.windowOf(model.count > 0 ? model.at(model.count - 1).shownBy : null) }
    Office.DocumentTips { parent: root.view ?? root; anchors.fill: parent; document: root.document; view: root.view }

    // A question is no window itself, but lies over one.
    function windowOf(shown) { return shown instanceof Window ? shown : shown?.parent?.Window.window ?? root.Window.window }
    function windowUnder(dialog) { return root.windowOf(model.under(dialog)?.shownBy) }
    // LibreOffice counts pixels of 15 twips for the places of its popups.
    function placeOf(dialog) {
        if (!root.view) return Qt.rect(0, 0, 0, 0)
        const at = root.view.toView(Qt.rect(dialog.place.x * 15, dialog.place.y * 15, 0, 0))
        const here = root.mapFromItem(root.view, at.x, at.y)
        return Qt.rect(here.x, here.y, 0, 0)
    }
}
