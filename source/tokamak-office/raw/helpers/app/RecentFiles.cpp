// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#include "RecentFiles.h"
#include "Places.h"

#include <QDateTime>
#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QSettings>

namespace
{
constexpr int most = 60;
const QString key = QStringLiteral("RecentFiles/documents");
}

RecentFiles *RecentFiles::instance()
{
    return appSingleton([] { return new RecentFiles; });
}

RecentFiles::RecentFiles(QObject *parent)
    : QObject(parent)
{
    const QJsonArray kept = QJsonDocument::fromJson(QSettings().value(key).toString().toUtf8()).array();
    for (const QJsonValue &one : kept)
        m_entries << Entry{QUrl(one[QLatin1String("url")].toString()), OfficeDocument::Kind(one[QLatin1String("kind")].toInt(-1)),
                           one[QLatin1String("opened")].toInteger(), one[QLatin1String("pinned")].toBool()};
}

void RecentFiles::write()
{
    QJsonArray kept;
    for (const Entry &entry : std::as_const(m_entries))
        kept << QJsonObject{{QStringLiteral("url"), entry.url.toString()}, {QStringLiteral("kind"), entry.kind}, {QStringLiteral("opened"), entry.opened}, {QStringLiteral("pinned"), entry.pinned}};
    QSettings settings;
    settings.setValue(key, QString::fromUtf8(QJsonDocument(kept).toJson(QJsonDocument::Compact)));
    settings.sync();
    Q_EMIT changed();
}

QVariantList RecentFiles::entries() const
{
    QVariantList list;
    for (const Entry &entry : m_entries) {
        const QFileInfo file(entry.url.toLocalFile());
        const bool remote = !entry.url.isLocalFile();
        list << QVariantMap{{QStringLiteral("url"), entry.url}, {QStringLiteral("name"), QFileInfo(entry.url.fileName()).completeBaseName()},
                            {QStringLiteral("folder"), Places::folderOf(entry.url)}, {QStringLiteral("kind"), entry.kind}, {QStringLiteral("opened"), entry.opened},
                            {QStringLiteral("edited"), remote ? entry.opened : file.lastModified().toMSecsSinceEpoch()}, {QStringLiteral("pinned"), entry.pinned},
                            {QStringLiteral("found"), remote || file.exists()}, {QStringLiteral("remote"), remote}};
    }
    return list;
}

void RecentFiles::record(const QUrl &file, OfficeDocument::Kind kind)
{
    if (file.isEmpty()) return;
    const QUrl real = Places::real(file);
    Entry entry{real, kind, QDateTime::currentMSecsSinceEpoch(), false};
    for (qsizetype i = m_entries.size() - 1; i >= 0; --i)
        if (m_entries[i].url == real) entry.pinned = m_entries.takeAt(i).pinned || entry.pinned;
    m_entries.prepend(entry);
    for (qsizetype i = m_entries.size() - 1; i >= 0 && m_entries.size() > most; --i)
        if (!m_entries[i].pinned) m_entries.removeAt(i);
    write();
}

void RecentFiles::moved(const QUrl &from, const QUrl &to)
{
    for (Entry &entry : m_entries)
        if (entry.url == Places::real(from)) entry.url = Places::real(to);
    write();
}

void RecentFiles::forget(const QUrl &file)
{
    m_entries.removeIf([&](const Entry &entry) { return entry.url == file; });
    write();
}

void RecentFiles::clear()
{
    m_entries.removeIf([](const Entry &entry) { return !entry.pinned; });
    write();
}

void RecentFiles::pin(const QUrl &file, bool pinned)
{
    for (Entry &entry : m_entries)
        if (entry.url == file) entry.pinned = pinned;
    write();
}
