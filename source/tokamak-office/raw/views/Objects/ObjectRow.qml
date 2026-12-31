// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import Office as Office

// The commands of a chart, a formula or another program's object selected.
Office.CommandRow {
    Office.ArrangeButton {}
    Office.AlignButton {}
    Office.CommandSeparator {}
    Office.CommandButton { command: "ObjectTitleDescription"; labelled: true; icon.name: "preferences-desktop-accessibility-symbolic"; label: i18nc("@action:button what the picture says for people who do not see it", "Alt Text…") }
    Office.CommandButton { command: "TransformDialog"; labelled: true; label: i18nc("@action:button", "Position and Size…") }
}
