// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#pragma once

#include "DialogWindow.h"
#include "OfficeDocument.h"

#include <QColor>
#include <QAbstractListModel>

// The windows LibreOffice has open over a document, the last opened last.
class DialogModel : public QAbstractListModel
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(OfficeDocument *document READ document WRITE setDocument NOTIFY documentChanged)
    Q_PROPERTY(int count READ count NOTIFY countChanged)

public:
    explicit DialogModel(QObject *parent = nullptr);

    int rowCount(const QModelIndex &parent = {}) const override { return parent.isValid() ? 0 : count(); }
    QVariant data(const QModelIndex &index, int role) const override;
    QHash<int, QByteArray> roleNames() const override { return {{Qt::UserRole, "dialog"}, {Qt::UserRole + 1, "kind"}}; }

    OfficeDocument *document() const { return m_document; }
    void setDocument(OfficeDocument *document);
    int count() const { return int(m_windows.size()); }
    Q_INVOKABLE DialogWindow *at(int index) const { return m_windows.value(index); }
    // The last opened dialog under `window`, for that one to stay over it.
    Q_INVOKABLE DialogWindow *under(DialogWindow *window) const;

    // What LibreOffice says, as OfficeDocument passes it on.
    void readDialog(const QVariantMap &message);
    void readWindow(const QVariantMap &message);

    DialogControl *findControl(const QString &name) const;
    void send(const QString &window, const QVariantMap &event);
    void closePicture(const QString &window);
    // The colour picked for `window`, or an invalid one for none.
    Q_INVOKABLE void answerColor(const QString &window, const QColor &color);

Q_SIGNALS:
    // LibreOffice waits for a colour other than this one, and for answerColor.
    void colorAsked(const QString &window, const QColor &color);
    void documentChanged();
    void countChanged();
    // Told whatever is sent, and to whom.
    void sent(const QString &window, const QVariantMap &event);

private:
    DialogWindow *window(const QString &id) const;
    void add(DialogWindow *window);
    void remove(const QString &id);
    void clear();

    QPointer<OfficeDocument> m_document;
    QList<DialogWindow *> m_windows;
    void sayColor(int times);
    void endColor(bool taken);
    // The picker answered last, which goes on talking until it is gone, the colour it is to take, and the one it is on.
    QString m_answered;
    QColor m_picked, m_shown;
};
