// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#include "DocumentVersions.h"
#include "Places.h"
#include "engine/FileFormats.h"

#include <KLocalizedString>
#include <QCryptographicHash>
#include <QDateTime>
#include <QDir>
#include <QFileInfo>
#include <QSet>
#include <QStandardPaths>
#include <fcntl.h>
#include <linux/fs.h>
#include <sys/ioctl.h>
#include <unistd.h>

namespace
{
constexpr qint64 hour = 3600LL * 1000, day = 24 * hour;
constexpr int mostRecent = 50;

QString root() { return QStandardPaths::writableLocation(QStandardPaths::AppDataLocation) + QStringLiteral("/versions/"); }
QString folderFor(const QUrl &document)
{
    const QUrl real = Places::real(document);
    const QString key = QString::fromLatin1(QCryptographicHash::hash(real.toEncoded(), QCryptographicHash::Sha1).toHex().left(12));
    return root() + key + QLatin1Char('-') + real.fileName().left(30);
}

// A version's file is "<ms>.odt", or "<ms> <name, percent-encoded>.odt" for a named one.
struct Entry {
    QFileInfo file;
    qint64 when;
    QString name;
};
QList<Entry> entriesIn(const QString &folder)
{
    QList<Entry> list;
    for (const QFileInfo &file : QDir(folder).entryInfoList(QDir::Files)) {
        const QString base = file.completeBaseName();
        bool stamped = false;
        const qint64 when = base.section(QLatin1Char(' '), 0, 0).toLongLong(&stamped);
        if (stamped) list << Entry{file, when, QUrl::fromPercentEncoding(base.section(QLatin1Char(' '), 1).toUtf8())};
    }
    std::sort(list.begin(), list.end(), [](const Entry &one, const Entry &other) { return one.when > other.when; });
    return list;
}
QString newPath(const QUrl &document, const QString &name, const QString &extension)
{
    const QString folder = folderFor(document);
    QDir().mkpath(folder);
    const QString suffix = name.isEmpty() ? QString() : QLatin1Char(' ') + QString::fromLatin1(QUrl::toPercentEncoding(name.left(40)));
    qint64 when = QDateTime::currentMSecsSinceEpoch();
    QString path;
    do path = QStringLiteral("%1/%2%3.%4").arg(folder).arg(when++).arg(suffix, extension);
    while (QFileInfo::exists(path));
    return path;
}

// Sharing the disk's blocks where the file system can: a large document costs nothing then.
bool copy(const QString &from, const QString &to)
{
    QFile source(from), target(to);
    if (!source.open(QIODevice::ReadOnly) || !target.open(QIODevice::WriteOnly)) return false;
    if (ioctl(target.handle(), FICLONE, source.handle()) == 0) return true;
    target.close();
    target.remove();
    return QFile::copy(from, to);
}
bool same(const QString &one, const QString &other)
{
    QFile a(one), b(other);
    return a.size() == b.size() && a.open(QIODevice::ReadOnly) && b.open(QIODevice::ReadOnly) && a.readAll() == b.readAll();
}

void thin(const QString &folder)
{
    const qint64 now = QDateTime::currentMSecsSinceEpoch();
    QSet<QString> kept;
    int recent = 0;
    for (const Entry &entry : entriesIn(folder)) {
        if (!entry.name.isEmpty()) continue;
        const qint64 age = now - entry.when;
        const QDate date = QDateTime::fromMSecsSinceEpoch(entry.when).date();
        QString place;
        if (age < hour) place = ++recent <= mostRecent ? QString::number(entry.when) : QStringLiteral("0");
        else if (age < day) place = QStringLiteral("hour%1").arg(entry.when / hour);
        else if (age < 30 * day) place = date.toString(Qt::ISODate);
        else place = QStringLiteral("week%1-%2").arg(date.year()).arg(date.weekNumber());
        if (kept.contains(place)) QFile::remove(entry.file.filePath());
        kept.insert(place);
    }
}
}

QVariantList DocumentVersions::versionsOf(const QUrl &document)
{
    QVariantList list;
    for (const Entry &entry : entriesIn(folderFor(document)))
        list << QVariantMap{{QStringLiteral("file"), QUrl::fromLocalFile(entry.file.filePath())}, {QStringLiteral("when"), entry.when},
                            {QStringLiteral("name"), entry.name}, {QStringLiteral("size"), entry.file.size()}};
    return list;
}

void DocumentVersions::keepBefore(const QUrl &document, const QString &path)
{
    if (QFileInfo(path).size() == 0) return;
    const QList<Entry> kept = entriesIn(folderFor(document));
    if (!kept.isEmpty() && same(kept.first().file.filePath(), path)) return;
    const QString version = newPath(document, {}, QFileInfo(path).suffix());
    if (!copy(path, version)) qWarning("Could not keep a version of %s", qPrintable(path));
    thin(folderFor(document));
}

void DocumentVersions::keep(OfficeDocument *document, const QUrl &file, const QString &name, const QJSValue &done)
{
    const QString extension = FileFormats::ownExtension(document->kind());
    document->exportTo(QUrl::fromLocalFile(newPath(file, nameFor(name), extension)), extension, {}, done);
}

void DocumentVersions::remove(const QUrl &version)
{
    if (QFileInfo(version.toLocalFile()).absoluteFilePath().startsWith(root())) QFile::remove(version.toLocalFile());
}

void DocumentVersions::moved(const QUrl &from, const QUrl &to)
{
    const QString there = folderFor(to);
    if (!QFileInfo::exists(there)) QDir().rename(folderFor(from), there);
}
