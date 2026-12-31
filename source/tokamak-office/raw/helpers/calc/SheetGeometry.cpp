// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#include "SheetGeometry.h"
#include "Protocol.h"

#include <QJsonDocument>
#include <QJsonObject>
#include <QTimerEvent>
#include <algorithm>
#include <cmath>

#define LOK_USE_UNSTABLE_API
#include <LibreOfficeKit/LibreOfficeKitEnums.h>

namespace
{
// "0:4 7 16383": whether the ones up to 4 are, then the ones up to 7 the other way, and so on.
QList<std::pair<int, bool>> flags(const QString &text)
{
    QList<std::pair<int, bool>> list;
    bool on = text.startsWith(QLatin1Char('1'));
    for (const QStringView part : QStringView(text).mid(text.indexOf(QLatin1Char(':')) + 1).split(QLatin1Char(' '), Qt::SkipEmptyParts)) {
        list << std::pair(part.toInt(), on);
        on = !on;
    }
    return list;
}
}

void SheetAxis::read(const QVariantMap &said)
{
    m_spans.clear();
    m_groups.clear();
    m_factor = 0;
    // What is hidden and what a filter hides, cut into the runs of one size.
    QList<QList<std::pair<int, bool>>> hiding{flags(said.value(QStringLiteral("hidden")).toString()), flags(said.value(QStringLiteral("filtered")).toString())};
    QList<qsizetype> at{0, 0};
    int next = 0;
    const QString sizes = said.value(QStringLiteral("sizes")).toString();
    for (const QStringView run : QStringView(sizes).split(QLatin1Char(' '), Qt::SkipEmptyParts)) {
        const qsizetype colon = run.indexOf(QLatin1Char(':'));
        const int size = run.left(colon).toInt(), last = run.mid(colon + 1).toInt();
        while (next <= last) {
            int until = last;
            bool hidden = false;
            for (int i = 0; i < 2; ++i) {
                while (at[i] < hiding[i].size() && hiding[i][at[i]].first < next) ++at[i];
                if (at[i] >= hiding[i].size()) continue;
                until = std::min(until, hiding[i][at[i]].first);
                hidden = hidden || hiding[i][at[i]].second;
            }
            if (!m_spans.isEmpty() && m_spans.last().size == size && m_spans.last().hidden == hidden) m_spans.last().last = until;
            else m_spans << Span{until, size, hidden};
            next = until + 1;
        }
    }
    // Levels apart by a space; in one, "first:how many:folded:shown,".
    const QString groups = said.value(QStringLiteral("groups")).toString();
    for (const QStringView level : QStringView(groups).split(QLatin1Char(' '), Qt::SkipEmptyParts)) {
        QList<Group> list;
        int number = -1;
        for (const QStringView one : level.split(QLatin1Char(','), Qt::SkipEmptyParts)) {
            const QList<QStringView> n = one.split(QLatin1Char(':'));
            ++number;
            // One inside a folded group is not seen.
            if (n.size() < 4 || n[3].toInt() == 0) continue;
            list << Group{n[0].toInt(), n[0].toInt() + n[1].toInt() - 1, n[2].toInt() != 0, number};
        }
        m_groups << list;
    }
}

double SheetAxis::pixels(const Span &span, double factor)
{
    return span.hidden || !span.size ? 0 : std::max(1.0, std::floor(span.size * factor));
}

void SheetAxis::measure(double factor) const
{
    if (m_factor == factor) return;
    m_factor = factor;
    m_ends.clear();
    m_ends.reserve(m_spans.size());
    double end = 0;
    int next = 0;
    for (const Span &span : m_spans) {
        end += (span.last - next + 1) * pixels(span, factor);
        next = span.last + 1;
        m_ends << end;
    }
}

qsizetype SheetAxis::spanOf(int index) const
{
    return std::lower_bound(m_spans.cbegin(), m_spans.cend(), index, [](const Span &span, int i) { return span.last < i; }) - m_spans.cbegin();
}

double SheetAxis::start(int index, double factor) const
{
    if (index <= 0 || m_spans.isEmpty()) return 0;
    measure(factor);
    const qsizetype span = spanOf(index);
    if (span >= m_spans.size()) return m_ends.last();
    return m_ends.at(span) - (m_spans.at(span).last - index + 1) * pixels(m_spans.at(span), factor);
}

int SheetAxis::at(double pixel, double factor) const
{
    if (m_spans.isEmpty()) return 0;
    measure(factor);
    qsizetype span = std::upper_bound(m_ends.cbegin(), m_ends.cend(), std::max(0.0, pixel)) - m_ends.cbegin();
    if (span >= m_spans.size()) {
        // Past the end: the last one seen.
        for (span = m_spans.size() - 1; span > 0 && pixels(m_spans.at(span), factor) == 0; --span) { }
        return m_spans.at(span).last;
    }
    return m_spans.at(span).last - int(std::ceil((m_ends.at(span) - std::max(0.0, pixel)) / pixels(m_spans.at(span), factor))) + 1;
}

int SheetAxis::twips(int index) const
{
    const qsizetype span = spanOf(index);
    return span < m_spans.size() ? m_spans.at(span).size : 0;
}

bool SheetAxis::hidden(int index) const
{
    const qsizetype span = spanOf(index);
    return span < m_spans.size() && m_spans.at(span).hidden;
}

SheetGeometry::SheetGeometry(QObject *parent)
    : QObject(parent)
{
}

void SheetGeometry::setDocument(OfficeDocument *document)
{
    if (m_document) m_document->disconnect(this);
    m_document = document;
    m_columns = m_rows = SheetAxis();
    m_frozenColumns = m_frozenRows = 0;
    if (!document) return;
    const auto due = [this] { m_due.start(0, this); };
    connect(document, &OfficeDocument::statusChanged, this, due);
    connect(document, &OfficeDocument::partChanged, this, due);
    connect(document, &OfficeDocument::callback, this, [due](int type) {
        if (type == LOK_CALLBACK_INVALIDATE_SHEET_GEOMETRY || type == LOK_CALLBACK_INVALIDATE_HEADER) due();
    });
    connect(document, &OfficeDocument::stateChanged, this, [this](const QString &command) {
        // "how many / how many there may be"
        const auto number = [&] { return m_document->state(command).toString().section(QLatin1Char('/'), 0, 0).trimmed().toInt(); };
        if (command == QLatin1String(".uno:FreezePanesColumn")) m_frozenColumns = number();
        else if (command == QLatin1String(".uno:FreezePanesRow")) m_frozenRows = number();
        else return;
        Q_EMIT changed();
    });
    due();
}

void SheetGeometry::setMirrored(bool mirrored)
{
    if (mirrored == m_mirrored) return;
    m_mirrored = mirrored;
    Q_EMIT changed();
}

void SheetGeometry::timerEvent(QTimerEvent *event)
{
    if (event->timerId() != m_due.timerId()) return QObject::timerEvent(event);
    m_due.stop();
    ask();
}

void SheetGeometry::ask()
{
    if (!m_document || m_document->status() != OfficeDocument::Ready || m_document->kind() != OfficeDocument::Spreadsheet) return;
    m_document->ask({Protocol::CommandValues, QStringLiteral(".uno:SheetGeometryData?columns=true&rows=true&sizes=true&hidden=true&filtered=true&groups=true")}, [self = QPointer(this)](const QCborValue &answer) {
        if (!self) return;
        const QVariantMap said = QJsonDocument::fromJson(answer.toString().toUtf8()).object().toVariantMap();
        if (said.isEmpty()) return;
        self->m_columns.read(said.value(QStringLiteral("columns")).toMap());
        self->m_rows.read(said.value(QStringLiteral("rows")).toMap());
        Q_EMIT self->changed();
    });
}

QString SheetGeometry::columnName(int column)
{
    QString name;
    for (int n = column + 1; n > 0; n = (n - 1) / 26) name.prepend(QChar(u'A' + (n - 1) % 26));
    return name;
}

QString SheetGeometry::rangeName(const QRect &cells)
{
    const QString from = columnName(cells.left()) + QString::number(cells.top() + 1);
    return cells.size() == QSize(1, 1) ? from : from + QLatin1Char(':') + columnName(cells.right()) + QString::number(cells.bottom() + 1);
}
