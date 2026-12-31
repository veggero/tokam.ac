// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import QtQuick.Layouts
import Office as Office

// What the window and the pages look like.
SettingsPage {
    defaultsOf: "appearance"

    SettingsSection {
        title: i18n("Colors")

        SettingsRow {
            text: i18n("Color scheme")
            description: i18n("Applies after a restart")
            keywords: i18nc("words the Settings search finds Color scheme by", "appearance theme dark light")
            SettingChoice {
                Layout.preferredWidth: 240
                choices: [{ id: "", text: i18n("Follow the system") }].concat(Office.SystemInfo.colorSchemes.map(s => ({ id: s.id, text: s.name })))
                value: Office.AppSettings.colorScheme
                onChosen: (id) => Office.AppSettings.colorScheme = id
            }
        }
        SettingsRow {
            text: i18n("Dark pages")
            description: i18n("With a dark color scheme, pages, sheets and slides are dark on screen too. They print and save as they are.")
            keywords: i18nc("words the Settings search finds Dark pages by", "night mode white page background document")
            setting: "darkPages"
        }
    }
}
