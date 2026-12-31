// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#include "Autosave.h"
#include "engine/FileFormats.h"

#include <QDateTime>
#include <QDir>
#include <QFileInfo>
#include <QJsonDocument>
#include <QJsonObject>
#include <QSaveFile>
#include <QStandardPaths>
#include <QUuid>

static QString folder()
{
    const QString path = QStandardPaths::writableLocation(QStandardPaths::AppDataLocation) + QStringLiteral("/recovery");
    QDir().mkpath(path);
    return path;
}
static QString baseOf(const QString &file) { return QFileInfo(file).path() + QLatin1Char('/') + QFileInfo(file).completeBaseName(); }

Autosave::Autosave()
    : m_base(folder() + QLatin1Char('/') + QUuid::createUuid().toString(QUuid::WithoutBraces))
{
}

Autosave::Autosave(const QString &file)
    : m_base(baseOf(file))
    , m_path(file)
    , m_when(QFileInfo(file).lastModified())
{
    lock();
}

void Autosave::lock()
{
    if (m_lock) return;
    m_lock = std::make_unique<QLockFile>(m_base + QStringLiteral(".lock"));
    // Held as long as the application runs, however old it gets.
    m_lock->setStaleLockTime(0);
    m_lock->tryLock(0);
}

QString Autosave::file(OfficeDocument::Kind kind)
{
    lock();
    return m_base + QStringLiteral(".new.") + FileFormats::ownExtension(kind);
}

void Autosave::written(const QUrl &document, const QString &name, OfficeDocument::Kind kind)
{
    const QString extension = FileFormats::ownExtension(kind), path = m_base + QLatin1Char('.') + extension;
    // The one before stays until the new one is whole.
    if (rename(QFile::encodeName(file(kind)).constData(), QFile::encodeName(path).constData()) != 0) return;
    m_path = path;
    m_when = QDateTime::currentDateTime();
    QSaveFile note(m_base + QStringLiteral(".json"));
    if (!note.open(QIODevice::WriteOnly)) return;
    note.write(QJsonDocument(QJsonObject{{QStringLiteral("file"), QFileInfo(path).fileName()}, {QStringLiteral("document"), document.toString()},
                                         {QStringLiteral("name"), name}, {QStringLiteral("kind"), kind}}).toJson());
    note.commit();
}

void Autosave::remove()
{
    for (const QString &path : {m_path, m_base + QStringLiteral(".json")})
        if (!path.isEmpty()) QFile::remove(path);
    m_path.clear();
    m_when = {};
}

QVariantList Autosave::leftBehind()
{
    QVariantList list;
    for (const QFileInfo &note : QDir(folder()).entryInfoList({QStringLiteral("*.json")}, QDir::Files, QDir::Time)) {
        QFile file(note.filePath());
        if (!file.open(QIODevice::ReadOnly)) continue;
        const QJsonObject said = QJsonDocument::fromJson(file.readAll()).object();
        const QFileInfo copy(folder() + QLatin1Char('/') + said[QLatin1String("file")].toString());
        QLockFile lock(baseOf(note.filePath()) + QStringLiteral(".lock"));
        lock.setStaleLockTime(0);
        if (!copy.isFile() || !lock.tryLock(0)) continue;
        list << QVariantMap{{QStringLiteral("recovery"), QUrl::fromLocalFile(copy.filePath())}, {QStringLiteral("document"), QUrl(said[QLatin1String("document")].toString())},
                            {QStringLiteral("name"), said[QLatin1String("name")].toString()}, {QStringLiteral("kind"), said[QLatin1String("kind")].toInt()},
                            {QStringLiteral("when"), copy.lastModified()}};
    }
    return list;
}

void Autosave::discard(const QUrl &recovery)
{
    Autosave left(recovery.toLocalFile());
    left.remove();
}
