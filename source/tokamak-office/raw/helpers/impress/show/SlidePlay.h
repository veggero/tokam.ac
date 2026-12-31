// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#pragma once

#include "ShowDeck.h"

#include <QPointF>

// One slide and how far its effects are. It is given the time (`now`, in seconds, of whoever shows it), so what is
// painted from it is always the same for the same steps and time.
class SlidePlay : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(ShowDeck *deck READ deck WRITE setDeck NOTIFY slideChanged)
    Q_PROPERTY(int index READ index WRITE setIndex NOTIFY slideChanged)
    // Whether the slide is drawn.
    Q_PROPERTY(bool ready READ ready NOTIFY slideChanged)
    // How many steps have started, of how many. Setting it has them all done; -1 is the slide as it is edited, with everything on it.
    Q_PROPERTY(int step READ step WRITE setStep NOTIFY stepChanged)
    Q_PROPERTY(int steps READ steps NOTIFY slideChanged)
    Q_PROPERTY(QStringList notes READ notes NOTIFY slideChanged)
    Q_PROPERTY(QVariantList media READ media NOTIFY slideChanged)

public:
    using QObject::QObject;

    ShowDeck *deck() const { return m_deck; }
    void setDeck(ShowDeck *deck);
    int index() const { return m_index; }
    void setIndex(int index);
    bool ready() const { return m_slide != nullptr; }
    int step() const { return m_drawnWhole ? -1 : int(m_started.size()); }
    void setStep(int step);
    int steps() const { return m_slide ? int(m_slide->timeline.steps().size()) : 0; }
    QStringList notes() const { return m_slide ? m_slide->notes : QStringList(); }
    QVariantList media() const { return m_slide ? m_slide->media : QVariantList(); }
    const ShowSlidePtr &slide() const { return m_slide; }

    // Before its first step, at `now`. What starts with no click does.
    void begin(double now);
    // The next click: what is still moving gets to its end and the next step starts. False when there is none.
    bool next(double now);
    // Takes the last click back, with what it started. False when there was none.
    bool back(double now);
    void advance(double now);
    // Whether something still moves, or goes on for ever.
    bool moving() const { return m_moving; }
    // Whether everything that comes to an end has.
    bool settled() const { return m_settled; }
    // Whether a click would start something here.
    bool waiting() const { return m_slide && !m_drawnWhole && m_started.size() < m_slide->timeline.steps().size(); }
    // Only these effects, one after the other, `now` seconds after they started; with none named, all of the slide's. False once they are over.
    Q_INVOKABLE bool preview(const QStringList &effects, double now);

    // What a click at a place of the slide would do, as { does, where }: "effect" for a sequence of its own. Empty for nothing.
    Q_INVOKABLE QVariantMap under(const QPointF &place) const;
    // Where the effects have a shape that is at `where`, for its video to go with it: { rect, opacity, rotation }.
    Q_INVOKABLE QVariantMap placeOf(const QString &shape, const QRectF &where) const;
    void trigger(const QString &shape, double now);
    // Hides a shape, or shows it again: what some clicks on one do.
    void toggle(const QString &shape);

    const QHash<QString, LayerState> &states() const { return m_states; }

Q_SIGNALS:
    void slideChanged();
    void stepChanged();
    // Something looks different.
    void changed();
    // A sound to play, or what to do with a video: com.sun.star.presentation.EffectCommands.
    void soundCue(const QString &file);
    void mediaCue(const QString &shape, int command, double from);

private:
    struct Started {
        double at = 0; // what its time is counted from
        double before = 0; // the time its cues were played until
    };
    void take();
    void started(double at);
    void updateStates();
    void playCues(const Timeline::Step &step, Started &started, bool quiet = false);
    QList<Timeline::Passed> passed(const QList<Started> &started, qsizetype steps) const;
    QRectF rectOf(const QString &shape, const QRectF &where) const;

    QPointer<ShowDeck> m_deck;
    ShowSlidePtr m_slide;
    int m_index = -1;
    double m_now = 0;
    bool m_drawnWhole = true, m_moving = false, m_settled = true;
    QList<Started> m_started;
    QList<QList<Started>> m_triggered;
    QSet<QString> m_toggled;
    QStringList m_previewed;
    QHash<QString, LayerState> m_states;
};
