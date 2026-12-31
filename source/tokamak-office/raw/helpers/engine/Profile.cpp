// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#include "Profile.h"
#include "EngineProcess.h"
#include "settings/EngineSettings.h"

#include <QDir>
#include <QFile>
#include <QLocale>
#include <QStandardPaths>
#include <QTemporaryDir>

// A folder of what a person adds, with what LibreOffice comes with there the first time: a normal profile of its own gets the same.
static void fill(const QString &kept, const QString &name)
{
    if (QFileInfo::exists(kept)) return;
    const QString data = QFileInfo(kept).path();
    QDir().mkpath(data);
    // Whole or not at all: another engine can be starting at the same time.
    QTemporaryDir made(data + QStringLiteral("/new-XXXXXX"));
    const QDir given(EngineProcess::libreOfficePath() + QStringLiteral("/../presets/") + name);
    for (const QString &file : given.entryList(QDir::Files)) {
        QFile::copy(given.filePath(file), made.filePath(file));
        QFile::setPermissions(made.filePath(file), QFile::ReadOwner | QFile::WriteOwner);
    }
    if (QDir().rename(made.path(), kept)) made.setAutoRemove(false);
}

void Profile::prepare(const QString &folder)
{
    const QString user = folder + QStringLiteral("/user");
    QDir().mkpath(user);

    for (const char *name : {"wordbook", "autocorr", "autotext", "config", "gallery", "template"}) {
        const QString kept = QStandardPaths::writableLocation(QStandardPaths::AppDataLocation) + QLatin1Char('/') + QLatin1String(name);
        fill(kept, QLatin1String(name));
        QFile::link(kept, user + QLatin1Char('/') + QLatin1String(name));
    }
    EngineSettings::write(folder);
}

QStringList Profile::spellingLanguages()
{
    static const QStringList languages = [] {
        QStringList found;
        for (const char *place : {"/usr/share/hunspell", "/usr/share/myspell/dicts", "/usr/share/myspell"})
            for (const QString &file : QDir(QLatin1String(place)).entryList({QStringLiteral("*.aff")}, QDir::Files))
                found << file.chopped(4);
        found.removeDuplicates();
        const QString own = QLocale::system().name();
        if (found.removeAll(own) > 0 || found.isEmpty()) found.prepend(own);
        return found;
    }();
    return languages;
}
