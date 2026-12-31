// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#include "OfficeCommand.h"

OfficeCommand::OfficeCommand(QObject *parent)
    : QObject(parent)
{
}

OfficeCommand::~OfficeCommand()
{
    if (m_document) m_document->unwatch(this);
}

void OfficeCommand::rewatch()
{
    if (!m_document) return;
    m_document->unwatch(this);
    if (!m_name.isEmpty()) m_document->watch(m_name, this);
}

void OfficeCommand::setDocument(OfficeDocument *document)
{
    if (m_document == document) return;
    if (m_document) {
        m_document->unwatch(this);
        m_document->disconnect(this);
    }
    m_document = document;
    rewatch();
    if (document) connect(document, &OfficeDocument::statusChanged, this, &OfficeCommand::stateChanged);
    Q_EMIT documentChanged();
    Q_EMIT stateChanged();
}

void OfficeCommand::setName(const QString &name)
{
    const QString full = name.isEmpty() ? name : OfficeDocument::fullName(name);
    if (m_name == full) return;
    m_name = full;
    rewatch();
    Q_EMIT nameChanged();
    Q_EMIT stateChanged();
}

void OfficeCommand::documentGone()
{
    m_document = nullptr;
    Q_EMIT documentChanged();
    Q_EMIT stateChanged();
}

bool OfficeCommand::enabled() const
{
    if (!m_document || m_document->status() != OfficeDocument::Ready) return false;
    return m_document->state(m_name).toString() != QLatin1String("disabled");
}

bool OfficeCommand::checked() const
{
    return m_document && m_document->state(m_name).toString() == QLatin1String("true");
}

QVariant OfficeCommand::value() const
{
    if (!m_document) return {};
    const QVariant state = m_document->state(m_name);
    const QString word = state.toString();
    return word == QLatin1String("disabled") || word == QLatin1String("enabled") ? QVariant() : state;
}

void OfficeCommand::trigger(const QVariantMap &arguments)
{
    if (m_document) m_document->run(m_name, arguments);
}
