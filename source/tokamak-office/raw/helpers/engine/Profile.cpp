// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#include "Profile.h"
#include "settings/EngineSettings.h"

#include <QDir>
#include <QFile>
#include <QLocale>
#include <QStandardPaths>

void Profile::prepare(const QString &folder)
{
    const QString user = folder + QStringLiteral("/user");
    QDir().mkpath(user);

    for (const char *name : {"wordbook", "autocorr"}) {
        const QString kept = QStandardPaths::writableLocation(QStandardPaths::AppDataLocation) + QLatin1Char('/') + QLatin1String(name);
        QDir().mkpath(kept);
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
