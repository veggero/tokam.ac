// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#pragma once

#include <QObject>
#include <QQmlEngine>

#include <memory>

class KSystemInhibitor;

// While `active`, the screen neither locks nor goes dark by itself, nor does the computer sleep.
class KeepAwake : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(bool active READ active WRITE setActive NOTIFY activeChanged)
    // What the desktop says keeps it awake.
    Q_PROPERTY(QString reason MEMBER m_reason)

public:
    explicit KeepAwake(QObject *parent = nullptr);
    ~KeepAwake() override;
    bool active() const { return m_inhibitor != nullptr; }
    void setActive(bool active);

Q_SIGNALS:
    void activeChanged();

private:
    QString m_reason;
    std::unique_ptr<KSystemInhibitor> m_inhibitor;
};
