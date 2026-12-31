// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#pragma once

#include "engine/OfficeDocument.h"

// The earlier versions of a document: one kept by each save, of the file as it
// was before it, and those kept under a name. Those of the last hour stay,
// then the newest of each hour for a day, of each day for a month, then of each week.
class DocumentVersions : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

public:
    using QObject::QObject;

    // [{ file, when, name, size }], the newest first.
    Q_INVOKABLE static QVariantList versionsOf(const QUrl &document);
    // `typed` as the name of a version; empty for none.
    Q_INVOKABLE static QString nameFor(const QString &typed) { return typed.simplified(); }
    // The document as it is now, under a name; `done(error)`.
    Q_INVOKABLE void keep(OfficeDocument *document, const QUrl &file, const QString &name, const QJSValue &done);
    Q_INVOKABLE static void remove(const QUrl &version);
    // The file at `path`, about to be written over, kept as the version of `document`.
    static void keepBefore(const QUrl &document, const QString &path);
    static void moved(const QUrl &from, const QUrl &to);
};
