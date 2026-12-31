// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#pragma once

#include "CppSingleton.h"

#include <QObject>
#include <QVariantList>
#include <QtQml/qqml.h>

// What the Settings window reads about this computer; what About copies for
// a problem report; and the application starting again, for settings read
// only at start.
class SystemInfo : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON
    // The installed colour schemes as [{ id, name }], by file name and display name.
    Q_PROPERTY(QVariantList colorSchemes READ colorSchemes CONSTANT)
    // "LibreOffice 26.2.7.3"
    Q_PROPERTY(QString libreOffice READ libreOffice CONSTANT)
    // The name of the account's owner, and its initials.
    Q_PROPERTY(QString userName READ userName CONSTANT)
    // Whether KDE's ways of sharing a file (Purpose) are installed.
    Q_PROPERTY(bool shares READ shares CONSTANT)
    // Whether the application starts again as it quits.
    Q_PROPERTY(bool restarting READ restarting WRITE setRestarting NOTIFY restartingChanged)

public:
    static SystemInfo *instance();
    static SystemInfo *create(QQmlEngine *, QJSEngine *) { return cppSingleton<SystemInfo>(); }

    static QVariantList colorSchemes();
    static QString libreOffice();
    static QString userName();
    bool shares() const;
    Q_INVOKABLE static QString initialsOf(const QString &name);

    // The version, Qt, LibreOffice and the system, a line each, put on the clipboard; what it put there.
    Q_INVOKABLE static QString copyReport();

    // A restart runs the application again with --reopen, once every window
    // has written down what it had open.
    static bool restarting();
    static void setRestarting(bool restart);

Q_SIGNALS:
    void restartingChanged();

private:
    // Not for QML to make one of its own.
    SystemInfo() = default;
};
