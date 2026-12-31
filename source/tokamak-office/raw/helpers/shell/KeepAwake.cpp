// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#include "KeepAwake.h"

#include <KSystemInhibitor>

KeepAwake::KeepAwake(QObject *parent) : QObject(parent) {}
KeepAwake::~KeepAwake() = default;

void KeepAwake::setActive(bool active)
{
    if (active == this->active()) return;
    if (active) m_inhibitor = std::make_unique<KSystemInhibitor>(m_reason, KSystemInhibitor::Types(KSystemInhibitor::Type::Idle) | KSystemInhibitor::Type::Suspend, nullptr);
    else m_inhibitor.reset();
    Q_EMIT activeChanged();
}
