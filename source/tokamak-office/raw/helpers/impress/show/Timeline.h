// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#pragma once

#include "Formula.h"
#include "TransitionLook.h"

#include <QColor>
#include <QHash>
#include <QJsonObject>
#include <QPointF>
#include <QRectF>
#include <QSet>

#include <limits>
#include <optional>
#include <vector>

// How a layer of a slide looks at a moment. Places and sizes are parts of the slide's.
struct LayerState {
    bool visible = true;
    double opacity = 1;
    double x = 0, y = 0, width = 0, height = 0; // its middle and its size
    double rotation = 0, skewX = 0, skewY = 0; // degrees, clockwise; skews as LibreOffice's, a part of the size
    double textScale = 1;
    bool bold = false, italic = false;
    bool dressed = false; // in the font and with the underline its effects give it
    std::optional<QColor> all, dim, fill, line, text;
    // A wipe over it: what is drawn of it is what TransitionLook `wipe` has reached.
    std::optional<TransitionLook> wipe;
    double wiped = 1;
    QRectF wipedOver; // of what, if not of the layer: what it is a part of
};

// The animations of one slide: what each layer looks like once so much time has passed since each click.
// Nothing here keeps the time: the same question always has the same answer, so a slide can be shown at any step
// of it, forwards or back, here and on the presenter's screen.
class Timeline
{
public:
    static constexpr double never = std::numeric_limits<double>::infinity();

    // What happens at a moment of a step besides moving something.
    struct Cue {
        double at = 0;
        QString target; // of a command: the media shape's layer
        QString sound; // a file to play
        int command = 0; // com.sun.star.presentation.EffectCommands
        double from = 0; // where in the media, seconds
    };

    // What one click starts, up to the next.
    struct Step {
        bool byItself = false; // starts with no click
        double length = 0; // until everything is still; what repeats until the end counts once
        bool endless = false;
        QList<Cue> cues;
        QStringList effects; // the ids of its effects
        int node = -1;
    };

    // How long ago each step of a sequence started, and how long it had when the next one did.
    struct Passed {
        double now = never;
        double untilNext = never;
    };

    Timeline() = default;
    // A layer before anything moves it.
    struct Layer {
        QRectF bounds;
        QColor fill, line, text;
    };
    // `pieces` are the layers the letters or the words of another are, in order.
    Timeline(const QJsonObject &tree, const QHash<QString, Layer> &layers, const QHash<QString, QStringList> &pieces = {});

    const QList<Step> &steps() const { return m_main; }
    // The sequences a click on something starts, by its name.
    struct Trigger {
        QString source;
        QList<Step> steps;
    };
    const QList<Trigger> &triggers() const { return m_triggers; }

    // Before anything has started.
    QHash<QString, LayerState> start() const;
    // After the steps `main` started, and those of the triggers.
    QHash<QString, LayerState> at(const QList<Passed> &main, const QList<QList<Passed>> &triggered = {}) const;
    // Only these effects, for a preview of them: the layers they do not name stay as at `start`.
    QHash<QString, LayerState> playing(const QStringList &effects, double now) const;
    double length(const QStringList &effects) const;

private:
    enum Attribute { None, Visibility, X, Y, Width, Height, Opacity, Rotation, SkewX, SkewY, TextScale, Weight, Posture, Dress, Color, DimColor, FillColor, LineColor, TextColor };
    // A value as it is written: a number, a formula of the shape, two of them, or a colour.
    struct Value {
        bool given = false;
        double number = 0;
        Formula formula;
        QList<Value> pair; // or a colour's hue in degrees, saturation and lightness
        QColor color;
        double of(const Formula::Shape &shape) const { return formula.isEmpty() ? number : formula.value(shape); }
    };
    struct Node {
        int type = 0;
        QString id, target;
        QString after; // the node whose end it begins at
        double begin = 0, simple = 0, repeats = 1;
        double start = 0; // in its step
        double active = 0, once = 0; // how long it goes on, and how long until it is still if what repeats for ever does so once
        int trigger = 0; // com.sun.star.presentation.EffectNodeType
        bool autoReverse = false, holds = true, untilNext = false, background = false;
        double acceleration = 0, deceleration = 0;
        QList<int> children;
        Attribute attribute = None;
        int transform = -1;
        Value from, to, by;
        QList<Value> values;
        QList<double> keyTimes;
        bool discrete = false, additive = false, hsl = false, clockwise = true;
        Formula formula;
        QList<QPointF> path;
        QList<double> pathLengths;
        TransitionLook look;
        bool in = true;
        double velocityX = 0, velocityY = 0, bounciness = 0;
        QString sound;
        int command = 0;
        double commandFrom = 0;
    };
    using States = QHash<QString, LayerState>;

    int read(const QJsonObject &from, const QString &target, double acceleration, double deceleration);
    void settle(int node, double start, QHash<QString, double> &ends);
    Step step(int node, bool byItself);
    void collect(int node, Step &step) const;
    static Value value(const QJsonValue &from);
    static void readPath(const QString &text, Node &node);
    void run(int node, double time, double untilNext, States &states) const;
    void apply(const Node &node, double t, double seconds, States &states) const;
    void applyColor(const Node &node, double t, LayerState &state, const Layer &layer) const;
    double number(const Node &node, const QList<double> &values, double from, double t) const;
    QList<int> order(const QStringList &effects, QList<double> &starts, double &length) const;
    void hide(int node, States &states, QSet<QString> &seen) const;
    // A paragraph goes where its shape goes, a letter where its paragraph.
    void follow(States &states) const;
    QStringList piecesOf(const QString &layer) const;

    std::vector<Node> m_nodes;
    QHash<QString, Layer> m_layers;
    QHash<QString, QStringList> m_pieces;
    QSet<QString> m_whole; // the shapes some effect moves with their paragraphs
    QList<Step> m_main;
    QList<Trigger> m_triggers;
};
