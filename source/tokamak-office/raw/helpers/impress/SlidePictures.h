// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#pragma once

#include "engine/OfficeDocument.h"

#include <QBasicTimer>
#include <QColor>
#include <QImage>
#include <QQuickPaintedItem>

// Small pictures of a document's slides, for all who show them: drawn by its engine one after the other,
// kept, and drawn again when the slide has changed.
class SlidePictures : public QObject
{
    Q_OBJECT

public:
    static SlidePictures *of(OfficeDocument *document);
    // What there is of it, maybe older than the slide or none; `changed` tells when a newer one has come.
    QImage picture(int part, int mode, int width);

Q_SIGNALS:
    void changed();
    // Some are out of date: whoever shows one asks again.
    void stale();

private:
    struct Entry {
        QImage image;
        bool current = false;
        int width = 0; // the widest asked for
        int drawn = 0; // and the one painted, or being so
    };
    using Key = std::pair<QString, int>; // the slide's hash, the mode
    explicit SlidePictures(OfficeDocument *document);
    void timerEvent(QTimerEvent *event) override;
    void onCallback(int type, const QString &payload);
    void next();

    OfficeDocument *const m_document;
    QHash<Key, Entry> m_entries;
    QList<Key> m_queue;
    bool m_drawing = false;
    QSize m_size; // of a slide, while its notes are what is edited
    QBasicTimer m_staleDue;
};

// One of them, with round corners.
class SlidePicture : public QQuickPaintedItem
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(OfficeDocument *document READ document WRITE setDocument NOTIFY documentChanged)
    Q_PROPERTY(int part MEMBER m_part WRITE setPart NOTIFY partChanged)
    // 0 for the slide, 1 for the page of its notes.
    Q_PROPERTY(int mode MEMBER m_mode WRITE setMode NOTIFY partChanged)
    Q_PROPERTY(qreal radius MEMBER m_radius NOTIFY partChanged)
    Q_PROPERTY(QColor borderColor MEMBER m_borderColor WRITE setBorderColor NOTIFY partChanged)

public:
    explicit SlidePicture(QQuickItem *parent = nullptr);
    OfficeDocument *document() const { return m_document; }
    void setDocument(OfficeDocument *document);
    void setPart(int part);
    void setMode(int mode);
    void setBorderColor(const QColor &color);
    void paint(QPainter *painter) override;

Q_SIGNALS:
    void documentChanged();
    void partChanged();

protected:
    void updatePolish() override;
    void geometryChange(const QRectF &geometry, const QRectF &old) override;
    void itemChange(ItemChange change, const ItemChangeData &data) override;

private:
    QPointer<OfficeDocument> m_document;
    QPointer<SlidePictures> m_pictures;
    int m_part = 0;
    int m_mode = 0;
    qreal m_radius = 4;
    QColor m_borderColor = QColor(10, 16, 28, 41);
    QImage m_image;
};
