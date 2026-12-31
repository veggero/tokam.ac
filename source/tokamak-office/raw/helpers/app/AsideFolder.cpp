// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#include "AsideFolder.h"

#include <QCoreApplication>
#include <QDir>
#include <QFileInfo>
#include <QStandardPaths>

std::unique_ptr<QTemporaryDir> asideFolder()
{
    const QString cache = QStandardPaths::writableLocation(QStandardPaths::CacheLocation), prefix = QStringLiteral("aside-");
    QDir folder(cache);
    folder.mkpath(QStringLiteral("."));
    static bool swept = false;
    if (!std::exchange(swept, true)) {
        const QStringList left = folder.entryList({prefix + QLatin1Char('*')}, QDir::Dirs);
        for (const QString &name : left) {
            const QFileInfo process(QStringLiteral("/proc/%1/exe").arg(name.section(QLatin1Char('-'), 1, 1)));
            if (QFileInfo(process.symLinkTarget()).fileName() != QFileInfo(QCoreApplication::applicationFilePath()).fileName())
                QDir(folder.filePath(name)).removeRecursively();
        }
    }
    return std::make_unique<QTemporaryDir>(folder.filePath(QStringLiteral("%1%2-XXXXXX").arg(prefix).arg(QCoreApplication::applicationPid())));
}
