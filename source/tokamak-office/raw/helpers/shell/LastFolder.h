// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#pragma once

#include <QObject>
#include <QStandardPaths>
#include <QString>
#include <QUrl>
#include <QtQml/qqml.h>
#include "CppSingleton.h"

class QQmlEngine;
class QJSEngine;

// Where the file dialogs open: the folder the last file was picked in, which
// the document's own folder becomes as soon as there is a document. Kept in
// the application's settings.
class LastFolder : public QObject {
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

    Q_PROPERTY(QUrl folder READ folder NOTIFY folderChanged)
    // Where a dialog for pictures opens: the last folder, or Pictures until a file has been picked anywhere.
    Q_PROPERTY(QUrl photoFolder READ photoFolder NOTIFY folderChanged)
    // Whether the desktop offers file and folder dialogs of its own; where it
    // does not, Qt's own one is used.
    Q_PROPERTY(bool nativeDialogs READ nativeDialogs CONSTANT)

public:
    // The one instance QML and C++ share.
    static LastFolder *instance();
    static LastFolder *create(QQmlEngine *, QJSEngine *) { return cppSingleton<LastFolder>(); }

    QUrl folder() const { return m_stored.isEmpty() ? standardFolder({ QStandardPaths::DocumentsLocation }) : nearest(m_stored); }
    QUrl photoFolder() const { return m_stored.isEmpty() ? standardFolder({ QStandardPaths::PicturesLocation, QStandardPaths::DocumentsLocation }) : nearest(m_stored); }
    static bool nativeDialogs();
    // A folder (a path or a file: URL) to open a dialog in: the folder itself,
    // or the nearest one above it that is there. A dialog asked to open in a
    // folder not made yet (the export folder before the first export, the last
    // folder since deleted) opens in the folder the app was started from.
    Q_INVOKABLE static QUrl nearest(const QString &folder);

    // The folder a picked file sits in.
    Q_INVOKABLE void remember(const QUrl &file);
    Q_INVOKABLE void rememberFolder(const QUrl &folder);
    // The file a save dialog's pick means. Qt's own dialog, the one used where
    // the desktop offers none, joins whatever is typed in its name field to its
    // folder: a whole path typed there comes back inside it ("Videos//home/me/a.qml",
    // "Videos/~/a.qml"), a folder that does not exist.
    Q_INVOKABLE static QUrl chosen(const QUrl &picked);
    // Moves an open or used file or folder dialog to `folder`. Qt's own
    // dialog, on a move, looks for the new folder's path in the old one and
    // takes the first folder after it; with only slashes there it crashes (Qt
    // 6.10's updateSelectedFile). That is the case of the folder it is in, typed
    // in its location field with a trailing slash, given back without one; such
    // a move goes by the root first.
    Q_INVOKABLE static void moveDialog(QObject *dialog, const QUrl &folder);

Q_SIGNALS:
    void folderChanged();

private:
    explicit LastFolder(QObject *parent = nullptr);
    void store(const QString &folder);
    // The first of `locations` there is a folder for, else home.
    static QUrl standardFolder(std::initializer_list<QStandardPaths::StandardLocation> locations);

    QString m_stored;
};
