// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick

// A dialog made the first time it is asked for, as MenuLoader makes a menu:
// the questions a document may ask (unsaved changes, a render running, a
// project to replace...) were each built with every document, a Kirigami
// dialog and its header, footer and selectable text, for questions most
// documents never ask. `sourceComponent` is the dialog; load() makes it in
// `host`, as if declared there, and `item` is it once made. Not a Loader: an
// Item's own `visible` would answer for a dialog not made yet.
QtObject {
    required property Item host
    property Component sourceComponent
    property var item: null
    // The dialog, made now if it was not yet.
    function load() {
        if (!item) item = sourceComponent.createObject(host)
        return item
    }
}
