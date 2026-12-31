// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#pragma once

#include <QFileInfo>
#include <QString>
#include <QUrl>

namespace Paths
{
// A path or a file: URL as a path.
inline QString localPath(const QString &pathOrUrl)
{
    return pathOrUrl.startsWith(QLatin1String("file:")) ? QUrl(pathOrUrl).toLocalFile() : pathOrUrl;
}
// Whether this runs in a Flatpak.
inline bool sandboxed() { return QFileInfo::exists(QStringLiteral("/.flatpak-info")); }
}
