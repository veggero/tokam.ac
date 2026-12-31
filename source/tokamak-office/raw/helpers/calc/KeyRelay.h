// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#pragma once

#include <QPointer>
#include <QQuickItem>

// Takes the keys of an item before it does: the ones in `keys` are told by
// caught(), all the others go to `to`, or on as usual without one.
class KeyRelay : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(QQuickItem *from READ from WRITE setFrom NOTIFY changed)
    Q_PROPERTY(QQuickItem *to MEMBER m_to NOTIFY changed)
    Q_PROPERTY(QList<int> keys MEMBER m_keys NOTIFY changed)

public:
    using QObject::QObject;
    QQuickItem *from() const { return m_from; }
    void setFrom(QQuickItem *from);

Q_SIGNALS:
    void changed();
    void caught(int key, int modifiers);

protected:
    bool eventFilter(QObject *watched, QEvent *event) override;

private:
    QPointer<QQuickItem> m_from;
    QPointer<QQuickItem> m_to;
    QList<int> m_keys;
};
