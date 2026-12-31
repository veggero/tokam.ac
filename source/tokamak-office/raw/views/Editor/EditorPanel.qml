// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick

// One panel at a side of an editor, and how its toggle in the footer looks.
QtObject {
    property string name
    property string text
    property string icon
    // What the panel holds, for the toggle's tip.
    property string description
    // Not when a button of the header opens it.
    property bool inFooter: true
    default property Component content
}
