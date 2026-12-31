// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#pragma once

#include "OfficeDocument.h"

// The files the application reads and writes, and what LibreOffice is told as it opens one.
class FileFormats : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON
public:
    using QObject::QObject;

    static QString loadOptions();
    static QString renderOptions();
    // What saveAs() calls the format of `file`: its extension, or the kind's own when it has none.
    static QString formatFor(const QUrl &file, OfficeDocument::Kind kind);

    // The kind a file opens as, by its extension; None for one it cannot open.
    Q_INVOKABLE static OfficeDocument::Kind kindOf(const QUrl &file);
    // Name filters for a file dialog: everything first, then by kind; with a kind, what it can be saved as.
    Q_INVOKABLE static QStringList openFilters();
    Q_INVOKABLE static QStringList saveFilters(OfficeDocument::Kind kind);
    // The extension a filter of saveFilters stands for.
    Q_INVOKABLE static QString extensionOf(const QString &filter);
    Q_INVOKABLE static QString ownExtension(OfficeDocument::Kind kind);
    // Whether LibreOffice can lock a file of this format with a password.
    Q_INVOKABLE static bool takesPassword(const QString &format);
    // Whether saving in this format may lose something ODF keeps.
    Q_INVOKABLE static bool isForeign(const QUrl &file);
    Q_INVOKABLE static QString kindName(OfficeDocument::Kind kind);
    // "Text Document", as a menu says what it makes; and what files of an extension are called, "Word Document".
    Q_INVOKABLE static QString typeName(OfficeDocument::Kind kind);
    Q_INVOKABLE static QString formatName(const QString &extension);
    Q_INVOKABLE static QString iconName(OfficeDocument::Kind kind);
    // Of a document in the format of its own.
    Q_INVOKABLE static QString mimeType(OfficeDocument::Kind kind);
};
