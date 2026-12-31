// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#include "Timeline.h"

#include <QJsonArray>
#include <QPainterPath>
#include <QtMath>

#include <cmath>
#include <functional>

namespace
{
constexpr double tiny = 1e-6;
// com.sun.star.animations.AnimationNodeType
enum NodeType { Par = 1, Seq, Iterate, Animate, Set, Motion, AnimateColor, Transform, Filter, Audio, Command, Physics };
// com.sun.star.presentation.EffectNodeType
enum EffectNode { OnClick = 1, WithPrevious, AfterPrevious, MainSequence, TimingRoot, InteractiveSequence };
// com.sun.star.animations.EventTrigger
enum Event { EndsOf = 2, EndEvent = 4, OnNext = 9 };

QString key(const char *name) { return QString::fromLatin1(name); }
double mixed(double from, double to, double t) { return from + (to - from) * t; }

// Slow at the start for `up` of the way and at the end for `down`, as SMIL says it.
double paced(double t, double up, double down)
{
    if (up + down <= 0 || up + down > 1) return t;
    const double whole = 1 - up / 2 - down / 2;
    if (t < up) return t * t / (2 * up) / whole;
    if (t <= 1 - down) return (t - up / 2) / whole;
    const double last = t - 1 + down;
    return (1 - down - up / 2 + last - last * last / (2 * down)) / whole;
}

QColor shifted(const QColor &from, double hue, double saturation, double lightness)
{
    float h = 0, s = 0, l = 0;
    from.getHslF(&h, &s, &l);
    return QColor::fromHslF(float(std::fmod(qMax(h, 0.0f) + hue / 360 + 2, 1.0)), float(qBound(0.0, double(s) + saturation, 1.0)), float(qBound(0.0, double(l) + lightness, 1.0)));
}
}

Timeline::Timeline(const QJsonObject &tree, const QHash<QString, Layer> &layers, const QHash<QString, QStringList> &pieces)
    : m_layers(layers), m_pieces(pieces)
{
    const QJsonArray sequences = tree[key("children")].toArray();
    for (const auto &entry : sequences) {
        const QJsonObject sequence = entry.toObject();
        const int kind = sequence[key("nodeType")].toInt();
        if (kind != MainSequence && kind != InteractiveSequence) continue;
        Trigger trigger;
        QList<Step> steps;
        const QJsonArray clicks = sequence[key("children")].toArray();
        for (const auto &click : clicks) {
            const QJsonValue begin = click.toObject()[key("begin")];
            const int node = read(click.toObject(), {}, 0, 0);
            if (begin.isObject() && trigger.source.isEmpty()) trigger.source = begin[key("source")].toString();
            m_nodes[size_t(node)].begin = 0;
            steps.append(step(node, begin.isDouble()));
        }
        if (kind == MainSequence) m_main = steps;
        else if (!steps.isEmpty()) m_triggers.append({trigger.source, steps});
    }
}

Timeline::Value Timeline::value(const QJsonValue &from)
{
    Value made;
    made.given = !from.isUndefined() && !from.isNull();
    if (from.isDouble()) {
        made.number = from.toDouble();
        made.color = QColor::fromRgb(QRgb(from.toInteger()) | 0xff000000u);
    } else if (from.isBool()) {
        made.number = from.toBool();
    } else if (from.isString()) {
        const QString text = from.toString();
        static const QStringList on{key("visible"), key("true"), key("bold"), key("italic"), key("ITALIC"), key("OBLIQUE")}, off{key("hidden"), key("false"), key("normal"), key("NONE")};
        if (on.contains(text)) made.number = 1;
        else if (!off.contains(text)) made.formula = Formula(text);
    } else if (from.isArray()) {
        const QJsonArray parts = from.toArray();
        for (const auto &part : parts) made.pair.append(value(part));
    }
    return made;
}

int Timeline::read(const QJsonObject &from, const QString &inherited, double acceleration, double deceleration)
{
    const int index = int(m_nodes.size());
    m_nodes.emplace_back();
    Node node;
    node.type = from[key("type")].toInt();
    node.id = from[key("id")].toString();
    node.target = from[key("target")].toString(inherited);
    node.trigger = from[key("nodeType")].toInt();
    node.acceleration = qMax(acceleration, from[key("acceleration")].toDouble());
    node.deceleration = qMax(deceleration, from[key("decelerate")].toDouble());
    node.autoReverse = from[key("autoReverse")].toBool();
    node.background = from[key("subItem")].toInt() == 1;

    const QJsonValue begin = from[key("begin")];
    if (begin.isObject()) {
        const int event = begin[key("trigger")].toInt();
        if (event == EndsOf || event == EndEvent) node.after = begin[key("node")].toString();
        node.begin = begin[key("offset")].toDouble();
    } else {
        node.begin = begin.toDouble();
    }

    const QJsonValue duration = from[key("duration")], repeats = from[key("repeatCount")], longest = from[key("repeatDuration")], end = from[key("end")];
    const bool container = node.type <= Iterate;
    node.simple = duration.isDouble() ? duration.toDouble() : container ? -1 : duration.toString() == key("INDEFINITE") ? never : 0;
    node.repeats = repeats.isDouble() ? qMax(0.0, repeats.toDouble()) : repeats.isString() ? never : 1;
    if (longest.isDouble() && node.simple > 0) node.repeats = longest.toDouble() / node.simple;
    node.untilNext = end.isObject() && end[key("trigger")].toInt() == OnNext;
    // What SMIL says of one that does not say.
    const int fill = from[key("fill")].toInt() ? from[key("fill")].toInt() : from[key("fillDefault")].toInt();
    node.holds = fill == 0 || fill == 5 ? !duration.isDouble() && repeats.isUndefined() && !end.isDouble() : fill != 1;

    static const QHash<QString, Attribute> attributes{
        {key("visibility"), Visibility}, {key("x"), X}, {key("y"), Y}, {key("width"), Width}, {key("height"), Height}, {key("opacity"), Opacity}, {key("rotate"), Rotation}, {key("charrotation"), Rotation},
        {key("skewx"), SkewX}, {key("skewy"), SkewY}, {key("charheight"), TextScale}, {key("charweight"), Weight}, {key("charposture"), Posture}, {key("charfontname"), Dress}, {key("charunderline"), Dress}, {key("color"), Color}, {key("dimcolor"), DimColor},
        {key("fillcolor"), FillColor}, {key("linecolor"), LineColor}, {key("charcolor"), TextColor}};
    node.attribute = attributes.value(from[key("attribute")].toString().toLower(), None);
    node.transform = node.type == Transform ? from[key("transform")].toInt() : -1;
    if (node.transform >= 2) node.attribute = node.transform == 2 ? Rotation : node.transform == 3 ? SkewX : SkewY;
    node.from = value(from[key("from")]);
    node.to = value(from[key("to")]);
    node.by = value(from[key("by")]);
    const QJsonArray values = from[key("values")].toArray(), times = from[key("keyTimes")].toArray();
    for (const auto &one : values) node.values.append(value(one));
    for (const auto &one : times) node.keyTimes.append(one.toDouble());
    node.discrete = from[key("calcMode")].toInt(1) == 0;
    node.additive = from[key("additive")].toInt() == 1;
    node.hsl = from[key("colorSpace")].toInt() == 1;
    node.clockwise = from[key("colorDirection")].toBool(true);
    node.formula = Formula(from[key("formula")].toString());

    if (node.type == Filter) {
        int type = from[key("transition")].toInt(), subtype = from[key("subtype")].toInt();
        bool forward = from[key("direction")].toBool(true);
        // On a shape, LibreOffice wipes where it would slide a slide.
        if (type == 36) {
            type = 1;
            forward = subtype == 97 || subtype == 98;
            subtype = subtype == 98 || subtype == 100 ? 2 : 1;
        }
        node.look = TransitionLook::of(type, subtype, forward, {});
        node.in = from[key("mode")].toBool(true);
    } else if (node.type == Motion) {
        readPath(from[key("path")].toString(), node);
    } else if (node.type == Physics) {
        node.velocityX = from[key("velocityX")].toDouble();
        node.velocityY = from[key("velocityY")].toDouble();
        node.bounciness = from[key("bounciness")].toDouble(0.1);
    } else if (node.type == Audio) {
        node.sound = from[key("source")].toString();
    } else if (node.type == Command) {
        node.command = from[key("command")].toInt();
        node.commandFrom = from[key("parameters")][key("MediaTime")].toDouble();
    }
    if (!node.target.isEmpty() && !node.background && node.type > Iterate) m_whole.insert(node.target);

    const QJsonArray children = from[key("children")].toArray();
    // One after the other, each of the text's words or letters does the same.
    const QStringList pieces = node.type == Iterate && from[key("iterateType")].toInt() ? piecesOf(node.target) : QStringList();
    const double apart = pieces.isEmpty() ? 0 : from[key("iterateInterval")].toDouble() * from[key("parts")].toDouble() / double(pieces.size());
    for (qsizetype i = 0; i < pieces.size(); ++i) {
        Node each;
        each.type = Par;
        each.target = pieces[i];
        each.begin = apart * double(i);
        each.simple = -1;
        for (const auto &child : children) each.children.append(read(child.toObject(), each.target, node.acceleration, node.deceleration));
        node.children.append(int(m_nodes.size()));
        m_nodes.push_back(each);
    }
    if (pieces.isEmpty()) for (const auto &child : children) node.children.append(read(child.toObject(), node.target, node.acceleration, node.deceleration));
    m_nodes[size_t(index)] = node;
    return index;
}

QStringList Timeline::piecesOf(const QString &layer) const
{
    QStringList made = m_pieces.value(layer);
    for (int paragraph = 0; paragraph < m_layers.size(); ++paragraph) made += m_pieces.value(layer + u'_' + QString::number(paragraph));
    return made;
}

// The shape's way, as an SVG path, in short straight pieces.
void Timeline::readPath(const QString &text, Node &node)
{
    QList<double> numbers;
    QPainterPath path;
    QChar command = u'M';
    QPointF control;
    const auto run = [&] {
        const bool relative = command.isLower();
        const char kind = command.toUpper().toLatin1();
        const int needed = kind == 'C' ? 6 : kind == 'S' || kind == 'Q' ? 4 : kind == 'H' || kind == 'V' ? 1 : kind == 'A' ? 7 : 2;
        if (kind == 'Z') path.closeSubpath();
        for (qsizetype at = 0; at + needed <= numbers.size() && kind != 'Z' && kind != 'E'; at += needed) {
            const QPointF here = path.currentPosition(), base = relative ? here : QPointF();
            const auto point = [&](qsizetype i) { return QPointF(numbers[at + i], numbers[at + i + 1]) + base; };
            switch (kind) {
            case 'M': at ? path.lineTo(point(0)) : path.moveTo(point(0)); break;
            case 'H': path.lineTo(numbers[at] + base.x(), here.y()); break;
            case 'V': path.lineTo(here.x(), numbers[at] + base.y()); break;
            case 'C': path.cubicTo(point(0), point(2), point(4)); control = point(2); break;
            case 'S': { const QPointF end = point(2), second = point(0); path.cubicTo(2 * here - control, second, end); control = second; break; }
            case 'Q': path.quadTo(point(0), point(2)); break;
            case 'A': path.lineTo(point(5)); break;
            default: path.lineTo(point(0));
            }
            if (kind != 'C' && kind != 'S') control = path.currentPosition();
        }
        numbers.clear();
    };
    for (qsizetype at = 0; at < text.size();) {
        const QChar c = text[at];
        if (c.isDigit() || c == u'.' || c == u'-' || c == u'+') {
            const qsizetype from = at++;
            bool dot = c == u'.';
            for (; at < text.size(); ++at) {
                const QChar next = text[at];
                const bool exponent = text[at - 1].toLower() == u'e';
                if (next.isDigit() || next.toLower() == u'e' || ((next == u'-' || next == u'+') && exponent)) continue;
                if (next != u'.' || dot) break;
                dot = true;
            }
            numbers.append(QStringView(text).mid(from, at - from).toDouble());
        } else {
            if (c.isLetter()) { run(); command = c; }
            ++at;
        }
    }
    run();
    // Drawn large, for Qt to cut the curves finely.
    constexpr double large = 4000;
    const QList<QPolygonF> pieces = path.toSubpathPolygons(QTransform::fromScale(large, large));
    double length = 0;
    for (const QPolygonF &piece : pieces) {
        for (const QPointF &point : piece) {
            const QPointF at = point / large;
            if (!node.path.isEmpty()) length += std::hypot(at.x() - node.path.last().x(), at.y() - node.path.last().y());
            node.path.append(at);
            node.pathLengths.append(length);
        }
    }
}

// When everything in a step is, from the step's start.
void Timeline::settle(int index, double start, QHash<QString, double> &ends)
{
    Node &node = m_nodes[size_t(index)];
    if (!node.after.isEmpty() && ends.contains(node.after)) node.begin += ends.value(node.after) - start;
    node.start = start + node.begin;
    if (node.type <= Iterate) {
        double longest = 0, once = 0, before = 0;
        const QList<int> children = node.children;
        for (const int child : children) {
            // In a sequence each one waits for the one before.
            if (node.type == Seq) m_nodes[size_t(child)].begin += before;
            settle(child, node.start, ends);
            const Node &made = m_nodes[size_t(child)];
            longest = qMax(longest, made.begin + made.active);
            once = qMax(once, made.begin + made.once);
            before = made.begin + made.once;
        }
        if (node.simple < 0) node.simple = longest;
        node.once = qMin(node.simple, once);
    } else {
        node.once = node.simple == never ? 0 : node.simple;
    }
    const double period = node.simple * (node.autoReverse ? 2 : 1);
    node.active = period > 0 ? period * node.repeats : 0;
    node.once *= (node.autoReverse ? 2 : 1) * (node.repeats == never ? 1 : node.repeats);
    if (!node.id.isEmpty()) ends.insert(node.id, node.start + node.once);
}

Timeline::Step Timeline::step(int index, bool byItself)
{
    QHash<QString, double> ends;
    settle(index, 0, ends);
    Step made;
    made.byItself = byItself;
    made.node = index;
    made.length = m_nodes[size_t(index)].once;
    made.endless = m_nodes[size_t(index)].active == never;
    collect(index, made);
    return made;
}

void Timeline::collect(int index, Step &step) const
{
    const Node &node = m_nodes[size_t(index)];
    if (node.trigger >= OnClick && node.trigger <= AfterPrevious) step.effects.append(node.id);
    if (node.type == Audio && !node.sound.isEmpty()) step.cues.append({node.start, {}, node.sound});
    if (node.type == Command) step.cues.append({node.start, node.target, {}, node.command, node.commandFrom});
    for (const int child : node.children) collect(child, step);
}

// The layers something shows are not there until it does.
void Timeline::hide(int index, States &states, QSet<QString> &seen) const
{
    const Node &node = m_nodes[size_t(index)];
    if (node.attribute == Visibility && !seen.contains(node.target) && states.contains(node.target)) {
        seen.insert(node.target);
        const bool shows = node.values.isEmpty() ? node.to.number > 0 : false;
        if (shows) states[node.target].visible = false;
    }
    for (const int child : node.children) hide(child, states, seen);
}

QHash<QString, LayerState> Timeline::start() const { return at({}); }

QHash<QString, LayerState> Timeline::at(const QList<Passed> &main, const QList<QList<Passed>> &triggered) const
{
    States states;
    for (auto layer = m_layers.cbegin(); layer != m_layers.cend(); ++layer) {
        LayerState state;
        state.x = layer->bounds.center().x();
        state.y = layer->bounds.center().y();
        state.width = layer->bounds.width();
        state.height = layer->bounds.height();
        states.insert(layer.key(), state);
    }
    QSet<QString> seen;
    for (const Step &step : m_main) hide(step.node, states, seen);
    for (const Trigger &trigger : m_triggers) for (const Step &step : trigger.steps) hide(step.node, states, seen);
    const auto runAll = [&](const QList<Step> &steps, const QList<Passed> &passed) {
        for (qsizetype i = 0; i < qMin(steps.size(), passed.size()); ++i) run(steps[i].node, passed[i].now, passed[i].untilNext, states);
    };
    runAll(m_main, main);
    for (qsizetype i = 0; i < qMin(m_triggers.size(), triggered.size()); ++i) runAll(m_triggers[i].steps, triggered[i]);
    follow(states);
    return states;
}

QList<int> Timeline::order(const QStringList &effects, QList<double> &starts, double &length) const
{
    QList<int> found;
    double start = 0;
    length = 0;
    for (size_t i = 0; i < m_nodes.size(); ++i) {
        const Node &node = m_nodes[i];
        if (node.trigger < OnClick || node.trigger > AfterPrevious || !effects.contains(node.id)) continue;
        if (node.trigger != WithPrevious) start = length;
        found.append(int(i));
        starts.append(start);
        length = qMax(length, start + node.begin + node.once);
    }
    return found;
}

double Timeline::length(const QStringList &effects) const
{
    QList<double> starts;
    double length = 0;
    order(effects, starts, length);
    return length;
}

QHash<QString, LayerState> Timeline::playing(const QStringList &effects, double now) const
{
    QList<double> starts;
    double length = 0;
    const QList<int> nodes = order(effects, starts, length);
    States states = at({});
    for (LayerState &state : states) state.visible = true;
    QSet<QString> seen;
    for (const int node : nodes) hide(node, states, seen);
    for (qsizetype i = 0; i < nodes.size(); ++i) run(nodes[i], now - starts[i], never, states);
    follow(states);
    return states;
}

void Timeline::run(int index, double time, double untilNext, States &states) const
{
    const Node &node = m_nodes[size_t(index)];
    double local = time - node.begin;
    if (local < -tiny) return;
    bool over = local >= node.active - tiny;
    if (node.untilNext && untilNext < node.start + local) {
        local = untilNext - node.start;
        over = true;
    } else if (over) {
        local = node.active;
    }
    if (over && !node.holds) return;

    double t = local;
    const double period = node.simple * (node.autoReverse ? 2 : 1);
    if (period > 0 && period != never) {
        // Something that repeats for ever has no end to stand at.
        if (local == never) t = period;
        else {
            const double turns = std::floor(local / period + tiny);
            t = local - turns * period;
            if (over && t < tiny && turns > 0) t = period;
        }
        if (t > node.simple) t = 2 * node.simple - t;
    }
    if (node.type <= Iterate) {
        for (const int child : node.children) run(child, t, untilNext, states);
        return;
    }
    if (!states.contains(node.target)) return;
    const double part = node.type == Set || node.simple <= 0 || node.simple == never ? 1 : qBound(0.0, t / node.simple, 1.0);
    apply(node, paced(part, node.acceleration, node.deceleration), t, states);
}

// Where between its values an animation is; `from` is what there was before it.
double Timeline::number(const Node &node, const QList<double> &values, double from, double t) const
{
    if (!values.isEmpty()) {
        const qsizetype count = values.size();
        const auto timeOf = [&](qsizetype i) { return i < node.keyTimes.size() ? node.keyTimes[i] : double(i) / double(node.discrete ? count : qMax<qsizetype>(1, count - 1)); };
        qsizetype i = 0;
        while (i + 1 < count && timeOf(i + 1) <= t + tiny) ++i;
        if (node.discrete || i + 1 >= count) return values[i];
        return mixed(values[i], values[i + 1], qBound(0.0, (t - timeOf(i)) / qMax(tiny, timeOf(i + 1) - timeOf(i)), 1.0));
    }
    return from;
}

void Timeline::apply(const Node &node, double t, double seconds, States &states) const
{
    LayerState &state = states[node.target];
    const Layer layer = m_layers.value(node.target);
    const Formula::Shape shape{layer.bounds.center().x(), layer.bounds.center().y(), layer.bounds.width(), layer.bounds.height()};

    // `was` is what the value was, for one that only says where to.
    const auto valueOf = [&](double was, const std::function<double(const Value &)> &read) {
        QList<double> values;
        for (const Value &value : node.values) values.append(read(value));
        double now;
        if (!values.isEmpty()) {
            now = number(node, values, was, t);
        } else {
            const double from = node.from.given ? read(node.from) : was;
            const double to = node.to.given ? read(node.to) : from + (node.by.given ? read(node.by) : 0);
            now = node.discrete ? (t < 0.5 ? from : to) : mixed(from, to, t);
        }
        return node.formula.isEmpty() ? now : node.formula.value(shape, now);
    };
    const auto plain = [&](double was) { return valueOf(was, [&](const Value &value) { return value.of(shape); }); };
    const auto part = [&](double was, qsizetype i) { return valueOf(was, [&](const Value &value) { return i < value.pair.size() ? value.pair[i].of(shape) : value.of(shape); }); };

    switch (node.type) {
    case Filter:
        if (node.look.family == TransitionLook::Wipe) {
            state.wipe = node.look;
            state.wiped = node.in ? t : 1 - t;
        } else {
            state.opacity *= node.in ? t : 1 - t;
        }
        return;
    case Motion: {
        if (node.path.isEmpty()) return;
        const double along = node.pathLengths.last() * t;
        qsizetype i = 0;
        while (i + 2 < node.path.size() && node.pathLengths[i + 1] < along) ++i;
        QPointF at = node.path[i];
        if (i + 1 < node.path.size()) {
            const double piece = node.pathLengths[i + 1] - node.pathLengths[i];
            at += (node.path[i + 1] - at) * (piece > 0 ? qBound(0.0, (along - node.pathLengths[i]) / piece, 1.0) : 1);
        }
        state.x = (node.additive ? state.x : shape.x) + at.x();
        state.y = (node.additive ? state.y : shape.y) + at.y();
        return;
    }
    case Physics: {
        // It falls to the bottom of the slide and jumps back a little less each time.
        constexpr double pull = 1.6;
        const double floor = qMax(shape.y, 1 - shape.height / 2);
        double y = shape.y, speed = node.velocityY, left = seconds;
        for (int i = 0; i < 40 && left > 0; ++i) {
            const double hit = (-speed + std::sqrt(qMax(0.0, speed * speed + 2 * pull * (floor - y)))) / pull;
            if (left < hit) {
                y += speed * left + pull * left * left / 2;
                break;
            }
            left -= hit;
            y = floor;
            speed = -(speed + pull * hit) * node.bounciness;
            if (std::abs(speed) < 0.02) break;
        }
        state.x = shape.x + node.velocityX * seconds;
        state.y = y;
        return;
    }
    case AnimateColor:
        applyColor(node, t, state, layer);
        return;
    case Transform:
        if (node.transform == 0) {
            state.x = part(state.x, 0);
            state.y = part(state.y, 1);
            return;
        }
        if (node.transform == 1) {
            state.width = shape.width * part(shape.width > 0 ? state.width / shape.width : 1, 0);
            state.height = shape.height * part(shape.height > 0 ? state.height / shape.height : 1, 1);
            return;
        }
        break;
    default: break;
    }

    switch (node.attribute) {
    case Visibility: state.visible = plain(state.visible) >= 0.5; break;
    case X: state.x = plain(state.x); break;
    case Y: state.y = plain(state.y); break;
    case Width: state.width = plain(state.width); break;
    case Height: state.height = plain(state.height); break;
    case Opacity: state.opacity = qBound(0.0, plain(state.opacity), 1.0); break;
    case Rotation: state.rotation = plain(state.rotation); break;
    case SkewX: state.skewX = plain(state.skewX); break;
    case SkewY: state.skewY = plain(state.skewY); break;
    case TextScale: state.textScale = plain(state.textScale); break;
    case Weight: state.bold = plain(state.bold) > (node.to.number > 1 ? 100 : 0.5); break;
    case Posture: state.italic = plain(state.italic) > 0.5; break;
    case Dress: state.dressed = true; break;
    case Color: case DimColor: case FillColor: case LineColor: case TextColor: applyColor(node, t, state, layer); break;
    case None: break;
    }
}

void Timeline::applyColor(const Node &node, double t, LayerState &state, const Layer &layer) const
{
    std::optional<QColor> &held = node.attribute == FillColor ? state.fill : node.attribute == LineColor ? state.line : node.attribute == TextColor ? state.text : node.attribute == DimColor ? state.dim : state.all;
    const QColor original = node.attribute == FillColor ? layer.fill : node.attribute == LineColor ? layer.line : layer.text.isValid() ? layer.text : layer.fill;
    const QColor was = held.value_or(original.isValid() ? original : QColor(Qt::black));
    // A colour is a number, or hue, saturation and lightness.
    const auto colorOf = [](const Value &value) { return value.pair.size() == 3 ? shifted(QColor::fromHslF(0, 0, 0), value.pair[0].number, value.pair[1].number, value.pair[2].number) : value.color; };
    QColor from = was, to = was;
    if (node.values.size() > 1) {
        const double at = qBound(0.0, t, 1.0) * double(node.values.size() - 1);
        const qsizetype i = qMin(qsizetype(at), node.values.size() - 2);
        from = colorOf(node.values[i]);
        to = colorOf(node.values[i + 1]);
        t = at - double(i);
    } else {
        if (node.from.given) from = colorOf(node.from);
        if (node.to.given) to = colorOf(node.to);
        else if (node.by.pair.size() == 3) {
            held = shifted(from, node.by.pair[0].number * t, node.by.pair[1].number * t, node.by.pair[2].number * t);
            return;
        }
    }
    if (node.discrete) held = t < 0.5 ? from : to;
    else if (node.hsl) {
        float a[3], b[3];
        from.getHslF(&a[0], &a[1], &a[2]);
        to.getHslF(&b[0], &b[1], &b[2]);
        for (float *hue : {&a[0], &b[0]}) *hue = qMax(*hue, 0.0f);
        if (node.clockwise && b[0] < a[0]) b[0] += 1;
        if (!node.clockwise && b[0] > a[0]) a[0] += 1;
        held = QColor::fromHslF(float(std::fmod(mixed(a[0], b[0], t), 1.0)), float(mixed(a[1], b[1], t)), float(mixed(a[2], b[2], t)));
    } else held = QColor::fromRgbF(float(mixed(from.redF(), to.redF(), t)), float(mixed(from.greenF(), to.greenF(), t)), float(mixed(from.blueF(), to.blueF(), t)));
}

void Timeline::follow(States &states) const
{
    // The paragraphs first: their letters go where they went.
    for (const QChar part : {u'_', u'.'}) {
        for (auto state = states.begin(); state != states.end(); ++state) {
            const qsizetype end = state.key().lastIndexOf(part);
            const QString whole = state.key().left(end);
            if (end < 0 || (part == u'_' && (state.key().contains(u'.') || !m_whole.contains(whole))) || !states.contains(whole)) continue;
            const LayerState &over = states[whole];
            const QRectF bounds = m_layers.value(whole).bounds;
            const double across = (bounds.width() > 0 ? over.width / bounds.width() : 1) * over.textScale, down = (bounds.height() > 0 ? over.height / bounds.height() : 1) * over.textScale;
            const double x = (state->x - bounds.center().x()) * across, y = (state->y - bounds.center().y()) * down;
            const double turn = qDegreesToRadians(over.rotation);
            state->x = over.x + x * std::cos(turn) - y * std::sin(turn);
            state->y = over.y + x * std::sin(turn) + y * std::cos(turn);
            state->width *= across;
            state->height *= down;
            state->rotation += over.rotation;
            state->skewX += over.skewX;
            state->skewY += over.skewY;
            state->visible = state->visible && over.visible;
            state->opacity *= over.opacity;
            state->bold = state->bold || over.bold;
            state->italic = state->italic || over.italic;
            state->dressed = state->dressed || over.dressed;
            for (const auto color : {&LayerState::all, &LayerState::dim, &LayerState::fill, &LayerState::line, &LayerState::text}) if (!((*state).*color)) (*state).*color = over.*color;
            if (over.wipe && !state->wipe) {
                state->wipe = over.wipe;
                state->wiped = over.wiped;
                state->wipedOver = over.wipedOver.isNull() ? bounds : over.wipedOver;
            }
        }
    }
}
