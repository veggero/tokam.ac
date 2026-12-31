// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#include "Places.h"
#include "engine/EngineProcess.h"
#include "engine/FileFormats.h"

#include <KLocalizedString>
#include <KUser>
#include <KZip>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QLocale>
#include <QStorageInfo>
#include <QSysInfo>

QUrl Places::real(const QUrl &file)
{
    if (!file.isLocalFile()) return file;
    const QFileInfo info(file.toLocalFile());
    return QUrl::fromLocalFile(info.exists() ? info.canonicalFilePath() : info.absoluteFilePath());
}

QString Places::folderOf(const QUrl &file)
{
    if (!file.isLocalFile()) {
        const QStringList folders = file.adjusted(QUrl::RemoveFilename).path().split(QLatin1Char('/'), Qt::SkipEmptyParts);
        return (QStringList{file.host().isEmpty() ? file.scheme() : file.host()} + folders).join(QStringLiteral(" › "));
    }
    const QString folder = QFileInfo(file.toLocalFile()).absolutePath(), home = QDir::homePath();
    return folder == home ? QStringLiteral("~") : folder.startsWith(home + QLatin1Char('/')) ? QLatin1Char('~') + folder.mid(home.size()) : folder;
}

QString Places::pathOf(const QUrl &file)
{
    return file.isLocalFile() ? file.toLocalFile() : file.toDisplayString();
}

bool Places::exists(const QUrl &file)
{
    return !file.isLocalFile() || QFileInfo::exists(file.toLocalFile());
}

QString Places::sizeOf(const QUrl &file)
{
    const QFileInfo info(file.toLocalFile());
    return info.isFile() ? QLocale().formattedDataSize(info.size()) : QString();
}

// Whether a LibreOffice of this user runs.
static bool libreOfficeRuns()
{
    const QStringList processes = QDir(QStringLiteral("/proc")).entryList({QStringLiteral("[0-9]*")}, QDir::Dirs);
    for (const QString &process : processes) {
        QFile name(QStringLiteral("/proc/%1/comm").arg(process));
        if (name.open(QIODevice::ReadOnly) && name.readAll().startsWith("soffice.bin")) return true;
    }
    return false;
}

QString Places::heldBy(const QString &path, const QString &own)
{
    const QFileInfo file(path);
    QFile lock(file.path() + QStringLiteral("/.~lock.") + file.fileName() + QLatin1Char('#'));
    if (!lock.open(QIODevice::ReadOnly)) return {};
    // "name,user,host,date,profile;", a comma in a name written "\,".
    const QString text = QString::fromUtf8(lock.readAll()).replace(QLatin1String("\\,"), QLatin1String("\x1f"));
    QStringList fields = text.section(QLatin1Char(';'), 0, 0).split(QLatin1Char(','));
    if (fields.size() < 5) return {};
    const bool ours = fields[2] == QSysInfo::machineHostName() && fields[1] == KUser().loginName();
    const QString profile = QUrl(fields[4]).toLocalFile();
    if (!own.isEmpty() && profile == own) return {};
    const bool engine = profile.contains(QLatin1String("/engine-"));
    if (ours && (engine ? !EngineProcess::runs(profile) : !libreOfficeRuns())) {
        lock.remove();
        return {};
    }
    if (ours) return engine ? QStringLiteral("Tokamak Office") : QStringLiteral("LibreOffice");
    const QString who = fields[0].trimmed().isEmpty() ? fields[1] : fields[0];
    return who.isEmpty() ? i18nc("@info who has a file open", "somebody else") : QString(who).replace(QLatin1Char('\x1f'), QLatin1Char(','));
}

static bool holds(const KArchiveDirectory *folder, const std::function<bool(const QString &)> &name)
{
    const QStringList entries = folder->entries();
    for (const QString &entry : entries) {
        if (name(entry)) return true;
        const KArchiveEntry *inside = folder->entry(entry);
        if (inside->isDirectory() && holds(static_cast<const KArchiveDirectory *>(inside), name)) return true;
    }
    return false;
}

bool Places::hasMacros(const QString &path)
{
    KZip zip(path);
    if (zip.open(QIODevice::ReadOnly)) {
        const KArchiveDirectory *root = zip.directory();
        return root->entry(QStringLiteral("Basic")) || root->entry(QStringLiteral("Scripts"))
            || holds(root, [](const QString &name) { return name == QLatin1String("vbaProject.bin"); });
    }
    // The old formats of Office name the folder of their macros in UTF-16.
    static const QStringList old{QStringLiteral("doc"), QStringLiteral("dot"), QStringLiteral("xls"), QStringLiteral("ppt"), QStringLiteral("pps")};
    QFile file(path);
    if (!old.contains(QFileInfo(path).suffix().toLower()) || file.size() > 64 * 1024 * 1024 || !file.open(QIODevice::ReadOnly)) return false;
    const QString folder = QStringLiteral("_VBA_PROJECT");
    return file.readAll().contains(QByteArray(reinterpret_cast<const char *>(folder.utf16()), folder.size() * 2));
}

QString Places::whyNotOpened(const QUrl &file, const QString &error)
{
    const QFileInfo info(file.toLocalFile());
    if (file.isLocalFile()) {
        if (!info.exists()) return i18n("There is no file at %1 any more.", info.filePath());
        if (info.isDir()) return i18n("It is a folder.");
        if (!info.isReadable()) return i18n("You do not have permission to read it.");
        if (info.size() == 0) return i18n("The file is empty.");
    }
    if (EngineProcess::libreOfficePath().isEmpty()) return i18n("LibreOffice, which reads and writes the documents, is not installed.");
    if (error.contains(QLatin1String("type detection failed")) || error.contains(QLatin1String("Unsupported URL")))
        return FileFormats::kindOf(file) == OfficeDocument::None ? i18n("It is not a document LibreOffice can read.")
                                                                 : i18n("Its contents are damaged, or are not what its name says.");
    if (error.contains(QLatin1String("0x")) || error.contains(QLatin1String("exception"))) return i18n("Its contents are damaged: LibreOffice could not read them.");
    return error.isEmpty() ? i18n("LibreOffice could not read it.") : error;
}

QString Places::whyNotSaved(const QString &path, const QString &error)
{
    const QFileInfo file(path), folder(file.absolutePath());
    if (!folder.exists()) return i18n("The folder %1 is not there any more.", folder.filePath());
    const QStorageInfo disk(folder.filePath());
    if (disk.isValid() && disk.isReadOnly()) return i18n("%1 can only be read, not written.", disk.rootPath());
    if (file.exists() ? !file.isWritable() : !folder.isWritable()) return i18n("You do not have permission to write in %1.", folder.filePath());
    if (disk.isValid() && disk.bytesAvailable() < 1024 * 1024) return i18n("The disk is full.");
    if (const QString who = heldBy(path); !who.isEmpty()) return i18n("It is open in %1.", who);
    if (error.contains(QLatin1String("no output filter"))) return i18n("LibreOffice cannot write files of this format.");
    return error.contains(QLatin1String("0x")) || error.isEmpty() ? i18n("LibreOffice could not write it.") : error;
}
