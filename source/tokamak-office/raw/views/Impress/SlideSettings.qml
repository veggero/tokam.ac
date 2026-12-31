// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick
import Office as Office

// The panel at the right of the slides: the slide itself, unless objects are selected on it.
Office.SidePanel {
    id: root

    required property Office.Slides slides

    Office.LayoutSection { slides: root.slides; visible: !root.slides.masters }
    Office.BackgroundSection { slides: root.slides }
    Office.TransitionSection { visible: !root.slides.masters }
    Office.FootSection { slides: root.slides; visible: !root.slides.masters }
}
