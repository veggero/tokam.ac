// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#pragma once

#include "engine/OfficeDocument.h"

// Where a document's file is: how it is named on screen, who else has it, and
// why it could not be read or written, in words.
class Places : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

public:
    using QObject::QObject;

    // The file itself, through the links that lead to it.
    Q_INVOKABLE static QUrl real(const QUrl &file);
    // "~/Documents", or "nas.local › Documents" for one that is not on this computer.
    Q_INVOKABLE static QString folderOf(const QUrl &file);
    // The path, or the address of a file elsewhere.
    Q_INVOKABLE static QString pathOf(const QUrl &file);
    Q_INVOKABLE static bool exists(const QUrl &file);
    // How large it is, as text; empty for one on another computer.
    Q_INVOKABLE static QString sizeOf(const QUrl &file);

    // Who has it open, by LibreOffice's lock file, but for the engine whose profile is `own`; empty for nobody. A
    // lock left by a crash is taken away.
    static QString heldBy(const QString &path, const QString &own = {});
    static bool hasMacros(const QString &path);
    static QString whyNotOpened(const QUrl &file, const QString &error);
    static QString whyNotSaved(const QString &path, const QString &error);
};
