// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#pragma once

#include "SlidePlay.h"

#include <QColor>
#include <QElapsedTimer>
#include <QQuickWindow>
#include <QTimer>

// A show of a presentation: which slide is up, what the next click does, and the change from one to the next.
// Its windows all paint from it, so they always show the same.
class SlideShow : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(ShowDeck *deck READ deck WRITE setDeck NOTIFY deckChanged)
    // The window whose frames it moves with.
    Q_PROPERTY(QQuickWindow *window READ window WRITE setWindow NOTIFY windowChanged)
    Q_PROPERTY(State state READ state NOTIFY stateChanged)
    // The slides there will be, by their places in the presentation, and which of them is up.
    Q_PROPERTY(QList<int> order READ order NOTIFY orderChanged)
    Q_PROPERTY(int position READ position NOTIFY slideChanged)
    Q_PROPERTY(int index READ index NOTIFY slideChanged)
    // The one after it, -1 when it is the last.
    Q_PROPERTY(int following READ following NOTIFY slideChanged)
    // Two slides at a time: the one that is up, and under it the next one, all ready.
    Q_PROPERTY(SlidePlay *first READ first CONSTANT)
    Q_PROPERTY(SlidePlay *second READ second CONSTANT)
    Q_PROPERTY(SlidePlay *play READ play NOTIFY slideChanged)
    // While one changes into the other.
    Q_PROPERTY(bool changing READ changing NOTIFY changingChanged)
    Q_PROPERTY(QVariantMap transition READ transition NOTIFY changingChanged)
    Q_PROPERTY(qreal progress READ progress NOTIFY progressChanged)
    // A screen all black or white over it, until the next thing done; transparent is none.
    Q_PROPERTY(QColor blank READ blank WRITE setBlank NOTIFY blankChanged)
    // Seconds since it started and since the slide came up, without the pauses.
    Q_PROPERTY(int elapsed READ elapsed NOTIFY elapsedChanged)
    Q_PROPERTY(int slideElapsed READ slideElapsed NOTIFY elapsedChanged)
    // How long the pause before starting over still is.
    Q_PROPERTY(int pauseLeft READ pauseLeft NOTIFY elapsedChanged)
    Q_PROPERTY(bool paused READ paused WRITE setPaused NOTIFY pausedChanged)
    // Notes how long each slide stays, for `rehearsed`.
    Q_PROPERTY(bool rehearsing READ rehearsing WRITE setRehearsing NOTIFY rehearsingChanged)

public:
    enum State { Off, Showing, Pausing, Ended };
    Q_ENUM(State)

    explicit SlideShow(QObject *parent = nullptr);

    ShowDeck *deck() const { return m_deck; }
    void setDeck(ShowDeck *deck);
    QQuickWindow *window() const { return m_window; }
    void setWindow(QQuickWindow *window);
    State state() const { return m_state; }
    QList<int> order() const { return m_order; }
    int position() const { return m_position; }
    int index() const { return m_order.value(m_position, -1); }
    int following() const;
    SlidePlay *first() { return &m_plays[0]; }
    SlidePlay *second() { return &m_plays[1]; }
    SlidePlay *play() { return &m_plays[m_front]; }
    bool changing() const { return m_changing; }
    QVariantMap transition() const { return m_transition; }
    qreal progress() const { return m_progress; }
    QColor blank() const { return m_blank; }
    void setBlank(const QColor &color);
    int elapsed() const { return int(counted(m_total)); }
    int slideElapsed() const { return int(counted(m_onSlide)); }
    int pauseLeft() const { return qMax(0, m_advance.remainingTime() / 1000 + 1); }
    bool paused() const { return m_paused; }
    void setPaused(bool paused);
    bool rehearsing() const { return m_rehearsing; }
    void setRehearsing(bool rehearsing);

    // From a slide on, -1 for where the settings say, through `custom` if it is the name of a custom show.
    Q_INVOKABLE void start(int slide = -1, const QString &custom = {});
    Q_INVOKABLE void end();
    // The next effect or slide, and the one before.
    Q_INVOKABLE void next();
    Q_INVOKABLE void previous();
    Q_INVOKABLE void nextSlide();
    Q_INVOKABLE void previousSlide();
    Q_INVOKABLE void toFirst();
    Q_INVOKABLE void toLast();
    // To any slide, hidden ones too.
    Q_INVOKABLE void goTo(int slide);
    // A click at a place of the slide, in parts of it: what is there, or the next thing.
    Q_INVOKABLE void click(const QPointF &place);
    Q_INVOKABLE void act(const QString &does, const QVariant &where);
    Q_INVOKABLE void resetTimer();

Q_SIGNALS:
    void deckChanged();
    void windowChanged();
    void stateChanged();
    void orderChanged();
    void slideChanged();
    void changingChanged();
    void progressChanged();
    void blankChanged();
    void elapsedChanged();
    void pausedChanged();
    void rehearsingChanged();
    // The last click was there, or Escape.
    void finished();
    // { index: seconds }
    void rehearsed(const QVariantMap &times);
    // A sound to play, `loops` until the next one; empty to stop it.
    void soundRequested(const QString &file, bool loops);
    void mediaRequested(const QString &shape, int command, double from);
    // A link, or a file by its whole address.
    void openRequested(const QString &address);

private:
    // How long something has been going on without the pauses.
    struct Count {
        double from = 0, before = 0;
    };
    double now() const { return double(m_clock.nsecsElapsed()) / 1e9; }
    double counted(const Count &count) const { return count.before + (m_paused || m_state != Showing ? 0 : now() - count.from); }
    void setState(State state);
    void tick();
    void move();
    void show(int position, bool withTransition, bool settled = false);
    void bring();
    void arrive();
    void prepareNext();
    void schedule();
    void noteTime();
    QVariantMap slideAt(int index) const;

    QPointer<ShowDeck> m_deck;
    QPointer<QQuickWindow> m_window;
    QMetaObject::Connection m_frames;
    SlidePlay m_plays[2];
    int m_front = 0;
    State m_state = Off;
    QList<int> m_order;
    int m_position = -1;
    // The slide on its way: waiting to be drawn, then changing.
    bool m_bringing = false, m_withTransition = false, m_settled = false, m_changing = false;
    QVariantMap m_transition;
    double m_changeFrom = -1, m_changeFor = 0;
    qreal m_progress = 0;
    QColor m_blank = Qt::transparent;
    QElapsedTimer m_clock;
    Count m_total, m_onSlide;
    QTimer m_advance, m_seconds;
    bool m_paused = false, m_rehearsing = false;
    QVariantMap m_times;
};
