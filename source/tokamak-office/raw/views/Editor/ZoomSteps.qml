// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import Office as Office

// Zooms a document from the middle of what is seen, to a size or to the next of the usual ones.
QtObject {
    id: root

    property Item view
    readonly property real zoom: root.view?.zoom ?? 1
    readonly property var steps: [0.25, 0.5, 0.75, 0.9, 1, 1.25, 1.5, 2, 3, 4]
    function set(zoom) {
        if (!root.view) return
        root.view.fit = Office.DocumentView.NoFit
        root.view.zoomAt(zoom, Qt.point(root.view.width / 2, root.view.height / 2))
    }
    function step(up) { root.set(up ? root.steps.find(s => s > root.zoom + 0.01) ?? 4 : root.steps.filter(s => s < root.zoom - 0.01).pop() ?? 0.1) }
}
