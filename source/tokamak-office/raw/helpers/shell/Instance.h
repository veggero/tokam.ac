// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#pragma once

#include "CppSingleton.h"

#include <QObject>
#include <QVariantMap>
#include <QtQml/qqml.h>

// One application for the session: another start of it hands over what it was
// asked for and ends. Over the session's D-Bus, as org.freedesktop.Application
// has it, so that a desktop can ask the same.
class Instance : public QObject
{
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.freedesktop.Application")
    QML_ELEMENT
    QML_SINGLETON

public:
    static Instance *instance();
    static Instance *create(QQmlEngine *, QJSEngine *) { return cppSingleton<Instance>(); }

    // Whether another one took `request`, { files, kind, template }. This one answers from now on otherwise.
    bool handOver(const QVariantMap &request);
    // Answers no more: the next start is an application of its own.
    static void leave();

public Q_SLOTS:
    Q_SCRIPTABLE void Activate(const QVariantMap &platform);
    Q_SCRIPTABLE void Open(const QStringList &files, const QVariantMap &platform);
    // "new-text", "new-spreadsheet", "new-presentation", or "new-from" with a template's address.
    Q_SCRIPTABLE void ActivateAction(const QString &action, const QVariantList &parameters, const QVariantMap &platform);

Q_SIGNALS:
    // A request of another start; an empty one only wants the window.
    void asked(const QVariantMap &request);

private:
    // Not for QML to make one of its own.
    Instance() = default;
};
