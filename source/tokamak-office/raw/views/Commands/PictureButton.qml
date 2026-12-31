// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import Office as Office

// Puts a picture from a file in the document.
Office.CommandButton {
    command: "InsertGraphic"
    labelled: true
    label: i18n("Picture")
}
