// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#include "SlidePlay.h"

using namespace Qt::StringLiterals;

void SlidePlay::setDeck(ShowDeck *deck)
{
    if (m_deck == deck) return;
    if (m_deck) m_deck->disconnect(this);
    m_deck = deck;
    if (deck) {
        connect(deck, &ShowDeck::slideReady, this, [this](int index) { if (index == m_index) take(); });
        connect(deck, &ShowDeck::changed, this, &SlidePlay::take);
    }
    take();
}

void SlidePlay::setIndex(int index)
{
    if (m_index == index) return;
    m_index = index;
    m_started.clear();
    m_toggled.clear();
    m_previewed.clear();
    take();
    Q_EMIT stepChanged();
}

void SlidePlay::take()
{
    const ShowSlidePtr slide = m_deck ? m_deck->slide(m_index) : nullptr;
    if (!slide && m_deck) m_deck->prepare(m_index);
    if (slide && m_slide && slide->hash != m_slide->hash) m_started.clear();
    m_slide = slide;
    m_triggered.resize(m_slide ? m_slide->timeline.triggers().size() : 0);
    updateStates();
    Q_EMIT slideChanged();
}

void SlidePlay::setStep(int step)
{
    if (step == this->step()) return;
    m_drawnWhole = step < 0;
    m_previewed.clear();
    m_started = QList<Started>(qMax(0, step), {-Timeline::never, Timeline::never});
    m_triggered.fill({});
    updateStates();
    Q_EMIT stepChanged();
}

void SlidePlay::begin(double now)
{
    m_now = now;
    m_drawnWhole = false;
    m_previewed.clear();
    m_toggled.clear();
    m_started.clear();
    m_triggered.fill({});
    if (m_slide && steps() && m_slide->timeline.steps().first().byItself) started(now);
    updateStates();
    Q_EMIT stepChanged();
}

void SlidePlay::started(double at) { m_started.append({at, -1}); }

bool SlidePlay::next(double now)
{
    if (!waiting()) return false;
    m_now = now;
    const auto &steps = m_slide->timeline.steps();
    if (!m_started.isEmpty()) {
        Started &last = m_started.last();
        last.at = qMin(last.at, now - steps[m_started.size() - 1].length);
        playCues(steps[m_started.size() - 1], last, true);
    }
    started(now);
    advance(now);
    Q_EMIT stepChanged();
    return true;
}

bool SlidePlay::back(double now)
{
    if (m_started.isEmpty() || !m_slide) return false;
    m_now = now;
    const auto &steps = m_slide->timeline.steps();
    qsizetype left = qMin(m_started.size(), steps.size()) - 1;
    while (left > 0 && steps[left].byItself) --left;
    if (steps[left].byItself) return false;
    m_started.resize(left);
    m_triggered.fill({});
    if (left) m_started.last().at = qMin(m_started.last().at, now - steps[left - 1].length);
    updateStates();
    Q_EMIT stepChanged();
    return true;
}

QList<Timeline::Passed> SlidePlay::passed(const QList<Started> &started, qsizetype steps) const
{
    QList<Timeline::Passed> made;
    for (qsizetype i = 0; i < qMin(started.size(), steps); ++i)
        made.append({m_now - started[i].at, i + 1 < started.size() ? qMax(0.0, started[i + 1].at - started[i].at) : Timeline::never});
    return made;
}

void SlidePlay::playCues(const Timeline::Step &step, Started &started, bool quiet)
{
    const double local = m_now - started.at;
    for (const Timeline::Cue &cue : step.cues) {
        if (cue.at > local || cue.at <= started.before || quiet) continue;
        if (cue.command) Q_EMIT mediaCue(cue.target, cue.command, cue.from);
        else Q_EMIT soundCue(cue.sound);
    }
    started.before = qMax(started.before, local);
}

void SlidePlay::advance(double now)
{
    m_now = now;
    if (!m_slide) return;
    const auto &steps = m_slide->timeline.steps();
    if (!m_drawnWhole && m_previewed.isEmpty()) {
        // What starts by itself does when the one before it is over.
        const qsizetype before = m_started.size();
        while (waiting() && steps[m_started.size()].byItself) {
            const double over = m_started.isEmpty() ? now : m_started.last().at + steps[m_started.size() - 1].length;
            if (over > now) break;
            started(over);
        }
        for (qsizetype i = 0; i < qMin(m_started.size(), steps.size()); ++i) playCues(steps[i], m_started[i]);
        for (qsizetype i = 0; i < m_triggered.size(); ++i)
            for (qsizetype j = 0; j < m_triggered[i].size(); ++j) playCues(m_slide->timeline.triggers()[i].steps[j], m_triggered[i][j]);
        if (m_started.size() != before) Q_EMIT stepChanged();
    }
    updateStates();
}

bool SlidePlay::preview(const QStringList &effects, double now)
{
    m_previewed = effects;
    if (effects.isEmpty() && m_slide) for (const auto &step : m_slide->timeline.steps()) m_previewed += step.effects;
    m_now = now;
    updateStates();
    return m_moving;
}

void SlidePlay::updateStates()
{
    m_moving = false;
    m_settled = true;
    if (!m_slide) {
        m_states.clear();
    } else if (!m_previewed.isEmpty()) {
        m_states = m_slide->timeline.playing(m_previewed, m_now);
        m_settled = m_now >= m_slide->timeline.length(m_previewed);
        m_moving = !m_settled;
    } else {
        const Timeline &timeline = m_slide->timeline;
        QList<QList<Timeline::Passed>> triggered;
        const auto look = [this](const QList<Timeline::Step> &steps, const QList<Started> &started) {
            for (qsizetype i = 0; i < qMin(steps.size(), started.size()); ++i) {
                const bool going = m_now - started[i].at < steps[i].length;
                m_settled = m_settled && !going;
                m_moving = m_moving || going || steps[i].endless;
            }
        };
        for (qsizetype i = 0; i < m_triggered.size(); ++i) {
            triggered.append(passed(m_triggered[i], timeline.triggers()[i].steps.size()));
            look(timeline.triggers()[i].steps, m_triggered[i]);
        }
        look(timeline.steps(), m_started);
        if (!m_drawnWhole && waiting() && timeline.steps()[m_started.size()].byItself) m_settled = false;
        m_states = timeline.at(passed(m_started, timeline.steps().size()), triggered);
        if (m_drawnWhole) for (LayerState &state : m_states) state.visible = true;
    }
    for (const QString &shape : std::as_const(m_toggled)) {
        for (auto state = m_states.begin(); state != m_states.end(); ++state)
            if (state.key() == shape || state.key().startsWith(shape + u'_')) state->visible = !state->visible;
    }
    Q_EMIT changed();
}

// Where a shape is by now, given where it was drawn.
QRectF SlidePlay::rectOf(const QString &shape, const QRectF &where) const
{
    const auto state = m_states.constFind(shape);
    if (state == m_states.constEnd()) return where;
    if (!state->visible || state->opacity < 0.05) return {};
    return {state->x - state->width / 2, state->y - state->height / 2, state->width, state->height};
}

QVariantMap SlidePlay::under(const QPointF &place) const
{
    if (!m_slide) return {};
    for (auto trigger = m_slide->triggers.cbegin(); trigger != m_slide->triggers.cend(); ++trigger)
        if (rectOf(trigger.key(), *trigger).contains(place)) return {{u"does"_s, u"effect"_s}, {u"where"_s, trigger.key()}};
    for (qsizetype i = m_slide->links.size(); i-- > 0;) {
        const ShowSlide::Link &link = m_slide->links[i];
        if (rectOf(link.shape, link.rect).contains(place)) return {{u"does"_s, link.does}, {u"where"_s, link.does == "hide"_L1 ? QVariant(link.shape) : link.where}};
    }
    return {};
}

QVariantMap SlidePlay::placeOf(const QString &shape, const QRectF &where) const
{
    const auto state = m_states.constFind(shape);
    const bool moved = state != m_states.constEnd() && state->visible;
    const double opacity = state == m_states.constEnd() ? 1 : state->visible ? state->opacity : 0;
    return {{u"rect"_s, opacity > 0 ? rectOf(shape, where) : where}, {u"opacity"_s, opacity}, {u"rotation"_s, moved ? state->rotation : 0}};
}

void SlidePlay::trigger(const QString &shape, double now)
{
    if (!m_slide) return;
    const auto &triggers = m_slide->timeline.triggers();
    for (qsizetype i = 0; i < triggers.size(); ++i) {
        if (triggers[i].source != shape) continue;
        // Once all of it was shown it starts again.
        if (m_triggered[i].size() >= triggers[i].steps.size()) m_triggered[i].clear();
        m_triggered[i].append({now, -1});
    }
    advance(now);
}

void SlidePlay::toggle(const QString &shape)
{
    if (!m_toggled.remove(shape)) m_toggled.insert(shape);
    updateStates();
}
