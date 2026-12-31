// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#pragma once

#include "OfficeDocument.h"

#include <QElapsedTimer>
#include <QQmlParserStatus>

// What a function of engine/scripts/ says, asked again whenever it may have changed:
//   OfficeQuery { document: Office.Editing.document; script: "writer.paragraph" }
class OfficeQuery : public QObject, public QQmlParserStatus
{
    Q_OBJECT
    QML_ELEMENT
    Q_INTERFACES(QQmlParserStatus)
    Q_PROPERTY(OfficeDocument *document READ document WRITE setDocument NOTIFY documentChanged)
    Q_PROPERTY(QString script MEMBER m_script WRITE setScript NOTIFY scriptChanged)
    Q_PROPERTY(QVariantMap arguments MEMBER m_arguments WRITE setArguments NOTIFY argumentsChanged)
    Q_PROPERTY(Follow follows MEMBER m_follows NOTIFY followsChanged)
    // Only what is shown needs asking.
    Q_PROPERTY(bool active MEMBER m_active WRITE setActive NOTIFY activeChanged)
    // Undefined until it has answered.
    Q_PROPERTY(QVariant value READ value NOTIFY valueChanged)

public:
    enum Follow {
        Place, // the cursor, the selection and how it looks
        Content, // anything in the document, when it has settled
        Nothing, // only when it or its arguments change, and refresh()
    };
    Q_ENUM(Follow)

    explicit OfficeQuery(QObject *parent = nullptr);

    OfficeDocument *document() const { return m_document; }
    void setDocument(OfficeDocument *document);
    void setScript(const QString &script);
    void setArguments(const QVariantMap &arguments);
    void setActive(bool active);
    QVariant value() const { return m_value; }

    Q_INVOKABLE void refresh();
    // Shows `value` until the next answer: what was just asked for, so a control does not jump back.
    Q_INVOKABLE void expect(const QVariantMap &values);

    void classBegin() override { m_complete = false; }
    void componentComplete() override;

Q_SIGNALS:
    void documentChanged();
    void scriptChanged();
    void argumentsChanged();
    void followsChanged();
    void activeChanged();
    void valueChanged();

private:
    void due(int milliseconds);
    void ask();

    QPointer<OfficeDocument> m_document;
    QString m_script;
    QVariantMap m_arguments;
    Follow m_follows = Place;
    bool m_active = true;
    bool m_complete = true;
    bool m_stale = true;
    bool m_asking = false;
    int m_expecting = 0;
    QVariant m_value;
    QTimer m_due;
    QElapsedTimer m_waiting;
    // What the last answer took, in milliseconds: a slow one is asked for less often.
    QElapsedTimer m_took;
    qint64 m_cost = 0;
};
