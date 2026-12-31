// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#pragma once

#include <QObject>
#include <QPointer>
#include <QQuickItem>
#include <QtQml/qqml.h>

// What a window holds for the views inside it: set on the window, read from
// any item in it. `search` is what the Settings window's search field holds;
// showSettings() reaches the window that opens Settings at a page.
class WindowContext : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_UNCREATABLE("WindowContext is an attached property")
    QML_ATTACHED(WindowContext)
    Q_PROPERTY(QString search READ search MEMBER m_search NOTIFY changed)

public:
    explicit WindowContext(QObject *owner);
    static WindowContext *qmlAttachedProperties(QObject *owner) { return new WindowContext(owner); }

    QString search() const { return held() ? held()->m_search : QString(); }
    Q_INVOKABLE void showSettings(const QString &category);

Q_SIGNALS:
    void changed();
    // On the window: a view asked for Settings, at the page `category` names.
    void settingsRequested(const QString &category);

private:
    // The window's own, which an item reads through; null for an item in no window.
    WindowContext *held() const;
    void follow();

    QPointer<QQuickItem> m_item;
    QMetaObject::Connection m_following;
    QString m_search;
};
