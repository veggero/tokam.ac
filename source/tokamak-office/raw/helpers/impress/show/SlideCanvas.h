// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#pragma once

#include "SlidePlay.h"

#include <QQuickItem>

// Paints a SlidePlay: every layer of its slide where its effects have brought it.
class SlideCanvas : public QQuickItem
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(SlidePlay *play READ play WRITE setPlay NOTIFY playChanged)

public:
    explicit SlideCanvas(QQuickItem *parent = nullptr);
    SlidePlay *play() const { return m_play; }
    void setPlay(SlidePlay *play);

Q_SIGNALS:
    void playChanged();

protected:
    QSGNode *updatePaintNode(QSGNode *old, UpdatePaintNodeData *) override;
    void geometryChange(const QRectF &now, const QRectF &before) override;

private:
    QPointer<SlidePlay> m_play;
};
