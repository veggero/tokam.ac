// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#pragma once

#include <QObject>
#include <QString>
#include <QVariantMap>
#include <QtQml/qqml.h>

#include <functional>

// The session's file manager, asked to show a file where it is.
class FileManager : public QObject {
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

public:
    using QObject::QObject;

    // Opens the folder `file` (a path or a file: URL) is in, with it picked,
    // through the portal or else FileManager1; a sandbox, or a session with
    // neither, opens the folder (a folder itself) as the system's URL handler does.
    Q_INVOKABLE static void show(const QString &file);
    // Asks the desktop portal's OpenURI `method` about the file at `path`, by a
    // descriptor of it as a Flatpak must name it; `otherwise` on an error reply.
    static void askPortal(const QString &method, const QString &path, const QVariantMap &options, const std::function<void()> &otherwise);
};
