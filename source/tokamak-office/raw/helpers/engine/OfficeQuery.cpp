// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#include "OfficeQuery.h"

OfficeQuery::OfficeQuery(QObject *parent)
    : QObject(parent)
{
    m_due.setSingleShot(true);
    connect(&m_due, &QTimer::timeout, this, &OfficeQuery::ask);
}

void OfficeQuery::setDocument(OfficeDocument *document)
{
    if (document == m_document) return;
    if (m_document) m_document->disconnect(this);
    m_document = document;
    m_value = {};
    if (document) {
        connect(document, &OfficeDocument::statusChanged, this, &OfficeQuery::refresh);
        connect(document, &OfficeDocument::partChanged, this, [this] { if (m_follows != Nothing) refresh(); });
        connect(document, &OfficeDocument::placeChanged, this, [this] { if (m_follows == Place) due(80); });
        // While it is typed in, now and then; once more when that ends.
        connect(document, &OfficeDocument::contentChanged, this, [this] { if (m_follows == Content) due(qMax(500, int(m_cost * 6))); });
    }
    Q_EMIT documentChanged();
    Q_EMIT valueChanged();
    refresh();
}

void OfficeQuery::setScript(const QString &script)
{
    if (script == m_script) return;
    m_script = script;
    Q_EMIT scriptChanged();
    refresh();
}

void OfficeQuery::setArguments(const QVariantMap &given)
{
    const QVariantMap arguments = OfficeDocument::plain(given);
    if (arguments == m_arguments) return;
    m_arguments = arguments;
    Q_EMIT argumentsChanged();
    refresh();
}

void OfficeQuery::setActive(bool active)
{
    if (active == m_active) return;
    m_active = active;
    Q_EMIT activeChanged();
    if (active && m_stale) due(0);
}

void OfficeQuery::componentComplete()
{
    m_complete = true;
    if (m_stale) due(0);
}

void OfficeQuery::refresh()
{
    due(0);
}

void OfficeQuery::due(int milliseconds)
{
    m_stale = true;
    if (!m_complete || !m_active || m_asking) return;
    if (!m_due.isActive()) m_waiting.start();
    // Not put off forever by changes that keep coming.
    else if (m_waiting.elapsed() > milliseconds * 5) return;
    m_due.start(milliseconds);
}

void OfficeQuery::ask()
{
    if (!m_document || m_document->status() != OfficeDocument::Ready || m_script.isEmpty() || m_asking) return;
    m_stale = false;
    m_asking = true;
    const int expected = m_expecting;
    m_took.start();
    m_document->callScript(m_script, m_arguments, [self = QPointer(this), of = m_document, expected](const QVariant &answer) {
        if (!self) return;
        self->m_asking = false;
        self->m_cost = self->m_took.elapsed();
        if (self->m_document != of) return self->refresh();
        // Asked before the last change was: the next answer has it.
        if (expected == self->m_expecting && answer != self->m_value) {
            self->m_value = answer;
            Q_EMIT self->valueChanged();
        }
        if (self->m_stale || expected != self->m_expecting) self->due(40);
    });
}

void OfficeQuery::expect(const QVariantMap &values)
{
    QVariantMap value = m_value.toMap();
    for (auto it = values.cbegin(); it != values.cend(); ++it) value.insert(it.key(), it.value());
    m_value = value;
    ++m_expecting;
    Q_EMIT valueChanged();
    due(80);
}
