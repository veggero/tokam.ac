// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#pragma once

#include "engine/OfficeDocument.h"

#include <QQuickItem>

// What is being edited where an item is: set on the root of a document's editor,
// read from anything in it, its menus and popups too.
//   Office.Editing.document    Office.Editing.view    Office.Editing.editor
class Editing : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_UNCREATABLE("Editing is an attached property")
    QML_ATTACHED(Editing)
    Q_PROPERTY(OfficeDocument *document READ document WRITE setDocument NOTIFY changed)
    // The DocumentView.
    Q_PROPERTY(QQuickItem *view READ view WRITE setView NOTIFY changed)
    // The DocumentEditor.
    Q_PROPERTY(QQuickItem *editor READ editor WRITE setEditor NOTIFY changed)

public:
    explicit Editing(QObject *owner);
    static Editing *qmlAttachedProperties(QObject *owner) { return new Editing(owner); }

    OfficeDocument *document() const { return m_holder ? m_holder->m_document.data() : nullptr; }
    QQuickItem *view() const { return m_holder ? m_holder->m_view.data() : nullptr; }
    QQuickItem *editor() const { return m_holder ? m_holder->m_editor.data() : nullptr; }
    void setDocument(OfficeDocument *document);
    void setView(QQuickItem *view);
    void setEditor(QQuickItem *editor);

Q_SIGNALS:
    void changed();

private Q_SLOTS:
    void find();

private:
    void hold();
    static QObject *above(QObject *object);

    QPointer<Editing> m_holder;
    QList<QMetaObject::Connection> m_following;
    QPointer<OfficeDocument> m_document;
    QPointer<QQuickItem> m_view;
    QPointer<QQuickItem> m_editor;
};
