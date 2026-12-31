// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#include "RecentColors.h"

void RecentColors::remember(const QString &hex) {
    if (hex.isEmpty()) return;
    m_colors.removeAll(hex);
    m_colors.prepend(hex);
    while (m_colors.size() > limit()) m_colors.removeLast();
    emit colorsChanged();
}

