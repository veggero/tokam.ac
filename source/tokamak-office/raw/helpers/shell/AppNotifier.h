// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#pragma once

#include "CppSingleton.h"

#include <QHash>
#include <QObject>
#include <QPointer>
#include <QVariantList>
#include <QtQml/qqml.h>

// The one place what the user has to know about is announced: a failure, a
// file changed by somebody else. A message is about the whole application, or
// about one document: then it shows while the document does, and goes with it.
class AppNotifier : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON
    // [{ id, severity, title, detail, transient, actions: [{ text, icon, key, arg, keeps }] }]:
    // those of the whole application and of the document on show.
    Q_PROPERTY(QVariantList messages READ messages NOTIFY messagesChanged)
    Q_PROPERTY(QObject *shownDocument READ shownDocument WRITE setShownDocument NOTIFY messagesChanged)
    // How long an info message lives, in ms, and one with a button.
    Q_PROPERTY(int infoTimeout READ infoTimeout CONSTANT)
    Q_PROPERTY(int actionTimeout READ actionTimeout CONSTANT)

public:
    enum Severity { Info, Warning, Error };
    Q_ENUM(Severity)

    static AppNotifier *instance();
    static AppNotifier *create(QQmlEngine *, QJSEngine *) { return cppSingleton<AppNotifier>(); }

    QVariantList messages() const;
    QObject *shownDocument() const { return m_shownDocument; }
    void setShownDocument(QObject *document);
    static int infoTimeout() { return 4000; }
    static int actionTimeout() { return 2 * infoTimeout(); }

    // The id of the message, which dismiss() takes. `document` is the one it is about, or null. An action
    // is told in actionInvoked() by its key; one that `keeps` may be cancelled, so the message stays.
    Q_INVOKABLE int post(AppNotifier::Severity severity, const QString &title, const QString &detail = {}, const QVariantList &actions = {}, QObject *document = nullptr);
    // `title`, saying the file at `path` was made, with a button that shows it in its folder, and one that `opens` it.
    Q_INVOKABLE int written(const QString &title, const QString &path, QObject *document = nullptr, bool opens = false);
    Q_INVOKABLE void invokeAction(int id, int action);
    Q_INVOKABLE void dismiss(int id);
    bool shows(int id) const;
    Q_INVOKABLE int lastId() const { return m_nextId - 1; }

    Q_INVOKABLE static QVariantMap action(const QString &text, const QString &icon, const QString &key, const QString &arg = {}, bool keeps = false);

Q_SIGNALS:
    void messagesChanged();
    void posted(int id);
    void actionInvoked(const QString &key, const QString &arg, QObject *document);

private:
    // Not for QML to make one of its own.
    AppNotifier() = default;

    QVariantList m_messages;
    // The document each message about one is about; compared, never followed.
    QHash<int, QObject *> m_owners;
    QPointer<QObject> m_shownDocument;
    int m_nextId = 1;
};
