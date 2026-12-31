// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#pragma once

#include "Autosave.h"

#include <QObject>
#include <QtQml/qqml.h>

// The work a crash left behind, for the welcome screen and the window's start.
class Recovery : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

public:
    using QObject::QObject;

    // [{ recovery, document, name, kind, when }], the newest first.
    Q_INVOKABLE static QVariantList leftBehind() { return Autosave::leftBehind(); }
    Q_INVOKABLE static void discard(const QUrl &recovery) { Autosave::discard(recovery); }
};
