// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#include "ShowDeck.h"

#include "Protocol.h"

#include <QCborArray>
#include <QFutureWatcher>
#include <QJsonDocument>
#include <QtConcurrentRun>

using namespace Qt::StringLiterals;

ShowDeck::~ShowDeck() { letGo(); }

// The engine keeps what it draws slides with until it is told.
void ShowDeck::letGo()
{
    if (m_document && !m_drawn.isEmpty()) m_document->send({Protocol::EndSlideshow});
}

void ShowDeck::setDocument(OfficeDocument *document)
{
    if (m_document == document) return;
    letGo();
    m_document = document;
    ++m_round;
    ++m_load;
    m_asked.clear();
    m_drawn.clear();
    m_slides.clear();
    Q_EMIT documentChanged();
    Q_EMIT changed();
}

void ShowDeck::setRoom(const QSize &room)
{
    if (m_room == room || room.isEmpty()) return;
    const QSize before = pictureSize();
    m_room = room;
    Q_EMIT roomChanged();
    if (pictureSize() == before) return;
    ++m_round;
    // The ones there are are shown at their old size until then.
    const QSet<int> wanted = m_asked + QSet<int>(m_drawn.keyBegin(), m_drawn.keyEnd());
    m_asked.clear();
    for (const int index : wanted) prepare(index);
}

QSize ShowDeck::pictureSize() const
{
    const QSizeF fits = QSizeF(aspect(), 1).scaled(m_room.boundedTo(QSize(3840, 2400)), Qt::KeepAspectRatio);
    return {qMax(1, qRound(fits.width())), qMax(1, qRound(fits.height()))};
}

void ShowDeck::load()
{
    if (!m_document) return;
    ++m_round;
    m_asked.clear();
    m_document->callScript(u"show.presentation"_s, {}, [this, self = QPointer(this), load = ++m_load](const QVariant &answer) {
        if (!self || load != m_load) return;
        const QVariantMap told = answer.toMap();
        m_size = QSizeF(told["width"_L1].toDouble(), told["height"_L1].toDouble());
        m_slides = told["slides"_L1].toList();
        m_settings = told["settings"_L1].toMap();
        m_shows = told["shows"_L1].toList();
        m_drawn.clear();
        Q_EMIT changed();
    });
}

void ShowDeck::prepare(int index)
{
    if (!m_document || index < 0 || index >= m_slides.size() || m_asked.contains(index)) return;
    const QSize picture = pictureSize();
    const ShowSlidePtr there = m_drawn.value(index);
    if (there && there->picture == picture) return;
    m_asked.insert(index);
    const int round = m_round;
    // Both answers come in the order they were asked for.
    const auto told = std::make_shared<QJsonObject>();
    m_document->ask({Protocol::CallScript, u"show.slide"_s, QString::fromUtf8(QJsonDocument(QJsonObject{{u"index"_s, index}}).toJson(QJsonDocument::Compact))}, [told](const QCborValue &answer) {
        *told = QJsonDocument::fromJson(answer.toArray().at(0).toString().toUtf8()).object();
    });
    const QCborArray draw{Protocol::RenderSlide, m_slides.at(index).toMap()["hash"_L1].toString(), index, picture.width(), picture.height()};
    const auto read = [this, index, round, told](const QCborValue &drawn, const QCborValue &dressed) {
        const auto watcher = new QFutureWatcher<ShowSlidePtr>(this);
        connect(watcher, &QFutureWatcher<ShowSlidePtr>::finished, this, [this, watcher, index, round] {
            watcher->deleteLater();
            if (round != m_round) return;
            m_asked.remove(index);
            m_drawn.insert(index, watcher->result());
            Q_EMIT slideReady(index);
        });
        watcher->setFuture(QtConcurrent::run([drawn, dressed, told, size = m_size] { return ShowSlide::read(drawn, dressed, *told, size); }));
    };
    m_document->ask(draw, [this, self = QPointer(this), index, round, told, read, draw](const QCborValue &drawn) {
        if (!self || round != m_round) return;
        if (!told->value("dressed"_L1).toBool()) return read(drawn, {});
        // Once more, in the font and with the underline its effects give the text.
        m_document->callScript(u"show.dress"_s, {{u"index"_s, index}}, {});
        m_document->ask(draw, [self, this, round, read, drawn](const QCborValue &dressed) { if (self && round == m_round) read(drawn, dressed); });
        m_document->callScript(u"show.undress"_s, {{u"index"_s, index}}, {});
    });
}

void ShowDeck::keep(const QList<int> &slides)
{
    m_drawn.removeIf([&slides](const std::pair<const int &, ShowSlidePtr &> &entry) { return !slides.contains(entry.first); });
}
