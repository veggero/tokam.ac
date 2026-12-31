// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#pragma once

#include "engine/OfficeDocument.h"

// What a new document can start from: the templates that come with the
// application, the user's own, and those LibreOffice has installed.
class Templates : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON
    // [{ id, name, kind, group, file, own }], in the order they are shown; only the application's have an id.
    Q_PROPERTY(QVariantList all READ all NOTIFY changed)

public:
    explicit Templates(QObject *parent = nullptr);

    QVariantList all() const { return m_all; }
    Q_INVOKABLE void lookAgain();
    // Where the one of the user's called `name` goes.
    Q_INVOKABLE static QUrl fileFor(const QString &name, OfficeDocument::Kind kind);
    // For SaveNameDialog: a typed name as a file can hold it, and whether there is one of that name.
    Q_INVOKABLE static QString nameFor(const QString &typed);
    Q_INVOKABLE bool contains(const QString &typed) const;
    Q_INVOKABLE void remove(const QUrl &file);
    Q_INVOKABLE void rename(const QUrl &file, const QString &name);

Q_SIGNALS:
    void changed();

private:
    QVariantList m_all;
};
