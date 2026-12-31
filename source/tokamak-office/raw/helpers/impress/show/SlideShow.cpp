// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#include "SlideShow.h"

using namespace Qt::StringLiterals;

SlideShow::SlideShow(QObject *parent)
    : QObject(parent)
{
    m_clock.start();
    m_advance.setSingleShot(true);
    m_seconds.setInterval(250);
    connect(&m_seconds, &QTimer::timeout, this, &SlideShow::elapsedChanged);
    connect(&m_advance, &QTimer::timeout, this, [this] {
        if (m_state == Pausing) return start(m_order.value(0));
        if (m_paused) return;
        play()->waiting() ? next() : nextSlide();
    });
    for (SlidePlay &play : m_plays) {
        connect(&play, &SlidePlay::soundCue, this, [this, &play](const QString &file) { if (&play == this->play()) Q_EMIT soundRequested(file, false); });
        connect(&play, &SlidePlay::mediaCue, this, [this, &play](const QString &shape, int command, double from) { if (&play == this->play()) Q_EMIT mediaRequested(shape, command, from); });
        connect(&play, &SlidePlay::slideChanged, this, [this] { if (m_bringing) bring(); });
    }
}

void SlideShow::setDeck(ShowDeck *deck)
{
    if (m_deck == deck) return;
    m_deck = deck;
    for (SlidePlay &play : m_plays) play.setDeck(deck);
    Q_EMIT deckChanged();
}

void SlideShow::setWindow(QQuickWindow *window)
{
    if (m_window == window) return;
    disconnect(m_frames);
    m_window = window;
    if (window) m_frames = connect(window, &QQuickWindow::afterAnimating, this, &SlideShow::tick);
    move();
    Q_EMIT windowChanged();
}

void SlideShow::setState(State state)
{
    if (m_state == state) return;
    for (Count *count : {&m_total, &m_onSlide}) *count = {now(), counted(*count)};
    m_state = state;
    state == Off ? m_seconds.stop() : m_seconds.start();
    Q_EMIT stateChanged();
}

QVariantMap SlideShow::slideAt(int index) const { return m_deck ? m_deck->slides().value(index).toMap() : QVariantMap(); }

int SlideShow::following() const
{
    if (m_position + 1 < m_order.size()) return m_order[m_position + 1];
    return m_deck && m_deck->settings()["endless"_L1].toBool() ? m_order.value(0, -1) : -1;
}

void SlideShow::start(int slide, const QString &custom)
{
    if (!m_deck || !m_deck->ready()) return;
    const QVariantMap settings = m_deck->settings();
    const QVariantList slides = m_deck->slides(), shows = m_deck->shows();
    if (m_state != Pausing) {
        const QString name = !custom.isEmpty() || slide >= 0 || settings["all"_L1].toBool() ? custom : settings["custom"_L1].toString();
        m_order.clear();
        for (const QVariant &show : shows) {
            if (name.isEmpty() || show.toMap()["name"_L1].toString() != name) continue;
            const QVariantList picked = show.toMap()["slides"_L1].toList();
            for (const QVariant &one : picked) if (one.toInt() >= 0) m_order.append(one.toInt());
        }
        if (m_order.isEmpty()) for (int i = 0; i < slides.size(); ++i) if (!slides[i].toMap()["hidden"_L1].toBool()) m_order.append(i);
        if (slide < 0) {
            const QString from = settings["first"_L1].toString();
            for (int i = 0; i < slides.size() && name.isEmpty() && !from.isEmpty(); ++i) if (slides[i].toMap()["name"_L1].toString() == from) slide = i;
        }
        if (m_order.isEmpty()) m_order.append(0);
        m_times.clear();
        m_total = {now(), 0};
        Q_EMIT orderChanged();
    }
    m_position = -1;
    m_blank = Qt::transparent;
    Q_EMIT blankChanged();
    setState(Showing);
    goTo(slide < 0 ? m_order.first() : slide);
}

void SlideShow::end()
{
    if (m_state == Off) return;
    noteTime();
    m_advance.stop();
    m_bringing = m_changing = false;
    Q_EMIT changingChanged();
    setState(Off);
    Q_EMIT soundRequested({}, false);
    if (m_rehearsing && !m_times.isEmpty()) Q_EMIT rehearsed(m_times);
    Q_EMIT finished();
    for (SlidePlay &play : m_plays) play.setIndex(-1);
}

void SlideShow::next()
{
    if (m_blank.alpha()) return setBlank(Qt::transparent);
    if (m_state == Pausing) return start(m_order.value(0));
    if (m_state == Ended) return end();
    // A click while a slide is on its way has it arrive.
    if (m_changing) return arrive();
    if (m_bringing) return;
    if (play()->next(now())) return move();
    nextSlide();
}

void SlideShow::previous()
{
    if (m_blank.alpha()) return setBlank(Qt::transparent);
    if (m_changing) arrive();
    if (m_state == Showing && play()->back(now())) return move();
    previousSlide();
}

void SlideShow::nextSlide()
{
    if (m_state == Off) return;
    if (m_state == Ended) return end();
    if (m_position + 1 < m_order.size()) return show(m_position + 1, true);
    noteTime();
    m_advance.stop();
    if (!m_deck->settings()["endless"_L1].toBool()) return setState(Ended);
    const double pause = m_deck->settings()["pause"_L1].toDouble();
    if (pause <= 0) return show(0, true);
    setState(Pausing);
    m_advance.start(int(pause * 1000));
}

void SlideShow::previousSlide()
{
    if (m_state == Off) return;
    if (m_state != Showing) {
        setState(Showing);
        return show(int(m_order.size()) - 1, false, true);
    }
    if (m_position > 0) show(m_position - 1, false, true);
    else show(0, false);
}

void SlideShow::toFirst() { show(0, true); }
void SlideShow::toLast() { show(int(m_order.size()) - 1, true); }

void SlideShow::goTo(int slide)
{
    if (!m_deck || slide < 0 || slide >= m_deck->slides().size()) return;
    qsizetype position = m_order.indexOf(slide);
    if (position < 0) {
        // One that is hidden, or not of this show: at its place if they are in order, or right after this one.
        position = std::is_sorted(m_order.cbegin(), m_order.cend()) ? std::lower_bound(m_order.cbegin(), m_order.cend(), slide) - m_order.cbegin() : m_position + 1;
        m_order.insert(position, slide);
        if (position <= m_position) ++m_position;
        Q_EMIT orderChanged();
    }
    show(int(position), true);
}

void SlideShow::show(int position, bool withTransition, bool settled)
{
    if (m_state == Off || position < 0 || position >= m_order.size()) return;
    if (m_changing) arrive();
    noteTime();
    m_advance.stop();
    if (m_state != Showing) setState(Showing);
    setBlank(Qt::transparent);
    m_position = position;
    m_bringing = true;
    m_withTransition = withTransition;
    m_settled = settled;
    SlidePlay &coming = m_plays[1 - m_front];
    coming.setIndex(m_order[position]);
    m_deck->prepare(m_order[position]);
    bring();
}

// Once the slide is drawn it takes the place of the one that was up.
void SlideShow::bring()
{
    SlidePlay &coming = m_plays[1 - m_front];
    if (!coming.ready() || coming.index() != index()) return;
    m_bringing = false;
    const QVariantMap slide = slideAt(index());
    m_transition = slide["transition"_L1].toMap();
    m_changeFor = m_transition["duration"_L1].toDouble();
    m_front = 1 - m_front;
    coming.setStep(m_settled ? coming.steps() : 0);
    m_onSlide = {now(), 0};
    m_changing = m_withTransition && m_transition["type"_L1].toInt() > 0 && m_changeFor > 0;
    m_progress = m_changing ? 0 : 1;
    m_changeFrom = -1;
    Q_EMIT progressChanged();
    Q_EMIT changingChanged();
    Q_EMIT slideChanged();
    if (!slide["sound"_L1].toString().isEmpty()) Q_EMIT soundRequested(slide["sound"_L1].toString(), slide["loopsSound"_L1].toBool());
    else if (slide["stopsSound"_L1].toBool()) Q_EMIT soundRequested({}, false);
    if (!m_changing) arrive();
    move();
}

// The slide is all there: its effects start, and the next one gets ready under it.
void SlideShow::arrive()
{
    if (m_changing) {
        m_changing = false;
        m_progress = 1;
        Q_EMIT progressChanged();
        Q_EMIT changingChanged();
    }
    if (!m_settled) play()->begin(now());
    move();
    prepareNext();
}

void SlideShow::prepareNext()
{
    const int before = m_order.value(m_position - 1, -1), after = following();
    m_deck->keep({index(), before, after, m_order.value(m_position + 2, -1)});
    if (after >= 0) {
        SlidePlay &coming = m_plays[1 - m_front];
        coming.setStep(0);
        coming.setIndex(after);
    }
    m_deck->prepare(before);
    m_deck->prepare(m_order.value(m_position + 2, -1));
}

void SlideShow::move()
{
    if (m_window) m_window->update();
    schedule();
}

void SlideShow::tick()
{
    if (m_state != Showing) return;
    const double time = now();
    if (m_changing) {
        // From the first frame that has it: the one before may have been long.
        if (m_changeFrom < 0) m_changeFrom = time;
        m_progress = qMin(1.0, (time - m_changeFrom) / m_changeFor);
        Q_EMIT progressChanged();
        if (m_progress >= 1) arrive();
        else m_window->update();
        return;
    }
    if (m_bringing || play()->index() < 0) return;
    if (!play()->moving() && play()->settled()) return;
    const bool before = play()->settled();
    play()->advance(time);
    m_window->update();
    if (play()->settled() && !before) schedule();
}

// The slides that go on by themselves do once everything on them is still, and so do their steps.
void SlideShow::schedule()
{
    if (m_state != Showing) return;
    m_advance.stop();
    const double after = slideAt(index()).value(u"after"_s, -1).toDouble();
    if (after < 0 || m_changing || m_bringing || m_paused || m_rehearsing || m_blank.alpha() || !play()->settled() || m_deck->settings()["manual"_L1].toBool()) return;
    m_advance.start(int(after * 1000));
}

void SlideShow::click(const QPointF &place)
{
    if (m_state == Showing && !m_changing && !m_blank.alpha()) {
        const QVariantMap there = play()->under(place);
        if (!there.isEmpty()) return act(there["does"_L1].toString(), there["where"_L1]);
        if (!m_deck->settings().value(u"clickChanges"_s, true).toBool() && !play()->waiting()) return;
    }
    next();
}

void SlideShow::act(const QString &does, const QVariant &where)
{
    if (does == "next"_L1) nextSlide();
    else if (does == "previous"_L1) previousSlide();
    else if (does == "first"_L1) toFirst();
    else if (does == "last"_L1) toLast();
    else if (does == "end"_L1) end();
    else if (does == "slide"_L1) goTo(where.toInt());
    else if (does == "sound"_L1) Q_EMIT soundRequested(where.toString(), false);
    else if (does == "open"_L1) Q_EMIT openRequested((m_deck->document() ? m_deck->document()->file() : QUrl()).resolved(QUrl(where.toString())).toString());
    else if (does == "hide"_L1) play()->toggle(where.toString());
    else if (does == "effect"_L1) play()->trigger(where.toString(), now());
    move();
}

void SlideShow::setBlank(const QColor &color)
{
    if (m_blank == color) return;
    m_blank = color;
    Q_EMIT blankChanged();
    schedule();
}

void SlideShow::setPaused(bool paused)
{
    if (m_paused == paused) return;
    for (Count *count : {&m_total, &m_onSlide}) *count = {now(), counted(*count)};
    m_paused = paused;
    Q_EMIT pausedChanged();
    Q_EMIT elapsedChanged();
    schedule();
}

void SlideShow::resetTimer()
{
    m_total = m_onSlide = {now(), 0};
    Q_EMIT elapsedChanged();
}

void SlideShow::setRehearsing(bool rehearsing)
{
    if (m_rehearsing == rehearsing) return;
    m_rehearsing = rehearsing;
    Q_EMIT rehearsingChanged();
}

// How long the slide that goes away was up; twice counts together.
void SlideShow::noteTime()
{
    if (m_state != Showing || !m_rehearsing || m_plays[m_front].index() < 0) return;
    const QString key = QString::number(play()->index());
    m_times[key] = qRound((m_times[key].toDouble() + counted(m_onSlide)) * 10) / 10.0;
    m_onSlide = {now(), 0};
}
