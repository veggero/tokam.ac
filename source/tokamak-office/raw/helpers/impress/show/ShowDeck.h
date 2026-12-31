// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#pragma once

#include "ShowSlide.h"
#include "engine/OfficeDocument.h"

#include <QPointer>
#include <QSize>
#include <QVariantMap>

// The slides of a presentation for a show of them: what is known of all, and the few that are drawn at a time.
class ShowDeck : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(OfficeDocument *document READ document WRITE setDocument NOTIFY documentChanged)
    // The room a slide has, in pixels. Slides are drawn as large as fits in it.
    Q_PROPERTY(QSize room READ room WRITE setRoom NOTIFY roomChanged)
    Q_PROPERTY(bool ready READ ready NOTIFY changed)
    Q_PROPERTY(qreal aspect READ aspect NOTIFY changed)
    // [{ name, title, hidden, transition, sound, stopsSound, loopsSound, after }]
    Q_PROPERTY(QVariantList slides READ slides NOTIFY changed)
    Q_PROPERTY(QVariantMap settings READ settings NOTIFY changed)
    // [{ name, slides: [index…] }]
    Q_PROPERTY(QVariantList shows READ shows NOTIFY changed)

public:
    using QObject::QObject;
    ~ShowDeck() override;

    OfficeDocument *document() const { return m_document; }
    void setDocument(OfficeDocument *document);
    QSize room() const { return m_room; }
    void setRoom(const QSize &room);
    bool ready() const { return !m_slides.isEmpty(); }
    qreal aspect() const { return m_size.isEmpty() ? 16.0 / 9 : m_size.width() / m_size.height(); }
    QVariantList slides() const { return m_slides; }
    QVariantMap settings() const { return m_settings; }
    QVariantList shows() const { return m_shows; }

    // Asks everything anew: what is there stays until the answer comes.
    Q_INVOKABLE void load();
    // Has a slide drawn, unless it is; `slideReady` when it is there.
    Q_INVOKABLE void prepare(int index);
    // Forgets the others.
    void keep(const QList<int> &slides);
    ShowSlidePtr slide(int index) const { return m_drawn.value(index); }

Q_SIGNALS:
    void documentChanged();
    void roomChanged();
    void changed();
    void slideReady(int index);

private:
    void letGo();
    QSize pictureSize() const;

    QPointer<OfficeDocument> m_document;
    QSize m_room{1920, 1080};
    QSizeF m_size;
    QVariantList m_slides, m_shows;
    QVariantMap m_settings;
    QHash<int, ShowSlidePtr> m_drawn;
    QSet<int> m_asked;
    int m_load = 0, m_round = 0; // what was asked before the last change is of no use any more
};
