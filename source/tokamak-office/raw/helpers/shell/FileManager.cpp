// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#include "FileManager.h"
#include "Paths.h"

#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusPendingCallWatcher>
#include <QDBusUnixFileDescriptor>
#include <QDesktopServices>
#include <QFile>
#include <QFileInfo>
#include <QUrl>

#include <fcntl.h>
#include <unistd.h>

using namespace Qt::StringLiterals;

namespace {

// Sends `call`, doing `otherwise` on an error reply: no such service, one too old to know the method,
// a Flatpak not allowed to reach it, or a portal stuck starting.
void ask(const QDBusMessage &call, const std::function<void()> &otherwise) {
    auto *answer = new QDBusPendingCallWatcher(QDBusConnection::sessionBus().asyncCall(call, 5000));
    QObject::connect(answer, &QDBusPendingCallWatcher::finished, answer, [otherwise](QDBusPendingCallWatcher *call) {
        if (call->isError()) otherwise();
        call->deleteLater();
    });
}

// Opens the folder `path` is in, or the folder itself, as the system's URL handler does.
void openFolder(const QString &path) {
    const QFileInfo info(path);
    QDesktopServices::openUrl(QUrl::fromLocalFile(info.isDir() ? path : info.path()));
}

} // namespace

void FileManager::askPortal(const QString &method, const QString &path, const QVariantMap &options, const std::function<void()> &otherwise) {
    const int fd = ::open(QFile::encodeName(path).constData(), O_PATH | O_CLOEXEC);
    if (fd < 0) return otherwise();
    QDBusMessage call = QDBusMessage::createMethodCall(u"org.freedesktop.portal.Desktop"_s, u"/org/freedesktop/portal/desktop"_s,
                                                       u"org.freedesktop.portal.OpenURI"_s, method);
    call << QString() << QVariant::fromValue(QDBusUnixFileDescriptor(fd)) << options;
    ::close(fd);
    ask(call, otherwise);
}

void FileManager::show(const QString &file) {
    // A path may hold a "#" or "%" a URL would read otherwise.
    const QString path = Paths::localPath(file);
    if (path.isEmpty()) return;
    // A sandbox asks nothing of the session; the URL handler it set says what would open.
    if (Paths::sandboxed()) return openFolder(path);
    // A Flatpak reaches the file manager only through the portal; with no portal, the file manager itself.
    QDBusMessage manager = QDBusMessage::createMethodCall(u"org.freedesktop.FileManager1"_s, u"/org/freedesktop/FileManager1"_s,
                                                          u"org.freedesktop.FileManager1"_s, u"ShowItems"_s);
    manager << QStringList{ QUrl::fromLocalFile(path).toString(QUrl::FullyEncoded) } << QString();
    askPortal(u"OpenDirectory"_s, path, {}, [manager, path] { ask(manager, [path] { openFolder(path); }); });
}
