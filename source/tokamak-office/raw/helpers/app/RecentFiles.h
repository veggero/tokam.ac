// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#pragma once

#include "engine/OfficeDocument.h"
#include "shell/CppSingleton.h"

// The documents opened last, kept in the application's settings.
class RecentFiles : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON
    // [{ url, name, folder, kind, opened, edited, pinned, found, remote }], the last opened first.
    Q_PROPERTY(QVariantList entries READ entries NOTIFY changed)

public:
    static RecentFiles *instance();
    static RecentFiles *create(QQmlEngine *, QJSEngine *) { return cppSingleton<RecentFiles>(); }

    QVariantList entries() const;
    void record(const QUrl &file, OfficeDocument::Kind kind);
    // The file is now somewhere else: its place and its pin go with it.
    void moved(const QUrl &from, const QUrl &to);
    Q_INVOKABLE void forget(const QUrl &file);
    // All but the pinned ones.
    Q_INVOKABLE void clear();
    Q_INVOKABLE void pin(const QUrl &file, bool pinned);
    // A drive may have been mounted, or a file moved, since.
    Q_INVOKABLE void lookAgain() { Q_EMIT changed(); }

Q_SIGNALS:
    void changed();

private:
    explicit RecentFiles(QObject *parent = nullptr);
    struct Entry {
        QUrl url;
        OfficeDocument::Kind kind = OfficeDocument::None;
        qint64 opened = 0;
        bool pinned = false;
    };
    void write();
    QList<Entry> m_entries;
};
