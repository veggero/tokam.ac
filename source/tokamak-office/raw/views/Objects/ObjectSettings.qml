// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import Office as Office

// What the objects selected look like: their fill, line, place, size, text. In a side panel, of any kind of document;
// `shown` says when something is selected.
Office.SidePanel {
    id: panel

    readonly property Office.ObjectLook look: Office.ObjectLook { active: panel.visible }
    readonly property bool shown: panel.look.count > 0
    function has(name) { return panel.look.now[name] !== undefined }
    readonly property var parts: panel.look.parts
    function any(...kinds) { return panel.parts.some(kind => kinds.includes(kind)) }

    Office.PictureSection { look: panel.look; visible: panel.any("picture") }
    Office.TableSection { look: panel.look; visible: panel.look.kind === "table" }
    Office.ChartSection { visible: panel.look.kind === "chart" }
    Office.MediaSection { look: panel.look; visible: panel.any("media") }
    Office.FillSection { look: panel.look; visible: panel.has("FillStyle") && !panel.parts.every(kind => ["line", "connector", "measure", "media"].includes(kind)) }
    Office.LineSection { look: panel.look; visible: panel.has("LineStyle") && !panel.any("media") }
    Office.PlaceSection { look: panel.look }
    Office.AroundSection { look: panel.look; visible: panel.has("AnchorType") }
    Office.TextBoxSection { look: panel.look; visible: panel.has("TextVerticalAdjust") && panel.any("shape", "text") }
    Office.EffectsSection { look: panel.look; visible: panel.has("Shadow") && !panel.any("media") }
    Office.DescriptionSection { look: panel.look; visible: panel.look.count === 1 }
}
