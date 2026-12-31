// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#include "LastFolder.h"
#include "Paths.h"

#include <QDir>
#include <QFileInfo>
#include <QSettings>
#include <private/qguiapplication_p.h>
#include <qpa/qplatformtheme.h>

using namespace Qt::StringLiterals;

namespace {
const QString kKey = u"Files/lastFolder"_s;
}

LastFolder::LastFolder(QObject *parent) : QObject(parent), m_stored(QSettings().value(kKey).toString()) {}

LastFolder *LastFolder::instance() { return appSingleton([] { return new LastFolder; }); }

QUrl LastFolder::standardFolder(std::initializer_list<QStandardPaths::StandardLocation> locations) {
    for (const auto location : locations)
        if (!QStandardPaths::locate(location, u"."_s, QStandardPaths::LocateDirectory).isEmpty())
            return QUrl::fromLocalFile(QStandardPaths::writableLocation(location));
    return QUrl::fromLocalFile(QDir::homePath());
}

bool LastFolder::nativeDialogs() {
    const QPlatformTheme *theme = QGuiApplicationPrivate::platformTheme();
    return theme && theme->usePlatformNativeDialog(QPlatformTheme::FileDialog) && !QCoreApplication::testAttribute(Qt::AA_DontUseNativeDialogs);
}

QUrl LastFolder::nearest(const QString &folder) {
    QString path = Paths::localPath(folder);
    if (path.isEmpty() || QDir::isRelativePath(path)) return QUrl(folder);
    path = QDir::cleanPath(path);
    while (!QFileInfo(path).isDir() && path != u"/") path = QFileInfo(path).path();
    return QUrl::fromLocalFile(path);
}

void LastFolder::remember(const QUrl &file) {
    const QString s = file.toString();
    const qsizetype slash = s.lastIndexOf(u'/');
    if (slash > 0) store(s.first(slash));
}

QUrl LastFolder::chosen(const QUrl &picked) {
    if (!picked.isLocalFile()) return picked;
    const QString path = picked.toLocalFile();
    // A path typed from the root starts at its own slash.
    const qsizetype root = path.lastIndexOf(u"//"_s);
    if (root >= 0) return QUrl::fromLocalFile(path.mid(root + 1));
    // One typed from home, unless the folder holds one really called "~".
    const qsizetype home = path.lastIndexOf(u"/~/"_s);
    if (home >= 0 && !QFileInfo(path.first(home + 2)).isDir()) return QUrl::fromLocalFile(QDir::homePath() + path.mid(home + 2));
    return picked;
}

void LastFolder::moveDialog(QObject *dialog, const QUrl &folder) {
    const QUrl from = dialog->property("currentFolder").toUrl();
    if (from == folder) return;
    const QString fromPath = from.toLocalFile(), toPath = folder.toLocalFile();
    const qsizetype at = toPath.isEmpty() ? -1 : fromPath.indexOf(toPath);
    const QString after = at >= 0 ? fromPath.sliced(at + toPath.size()) : QString();
    if (at >= 0 && after.count(u'/') == after.size())
        dialog->setProperty("currentFolder", QUrl::fromLocalFile(u"/"_s));
    dialog->setProperty("currentFolder", folder);
}

void LastFolder::rememberFolder(const QUrl &folder) {
    if (!folder.isEmpty()) store(folder.toString());
}

void LastFolder::store(const QString &folder) {
    if (m_stored == folder) return;
    m_stored = folder;
    QSettings().setValue(kKey, folder);
    Q_EMIT folderChanged();
}
