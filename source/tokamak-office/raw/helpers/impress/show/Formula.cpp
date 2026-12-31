// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#include "Formula.h"

#include <QVarLengthArray>

#include <cmath>

struct Formula::Reader {
    const QString text;
    QList<Step> steps;
    qsizetype at = 0;
    bool understood = true;

    bool take(QLatin1Char wanted)
    {
        while (at < text.size() && text[at].isSpace()) ++at;
        if (at >= text.size() || text[at] != wanted) return false;
        ++at;
        return true;
    }
    void sum()
    {
        product();
        while (understood) {
            if (take(QLatin1Char('+'))) { product(); steps.append(Step{Add}); }
            else if (take(QLatin1Char('-'))) { product(); steps.append(Step{Subtract}); }
            else break;
        }
    }
    void product()
    {
        single();
        while (understood) {
            if (take(QLatin1Char('*'))) { single(); steps.append(Step{Multiply}); }
            else if (take(QLatin1Char('/'))) { single(); steps.append(Step{Divide}); }
            else break;
        }
    }
    void single()
    {
        if (take(QLatin1Char('-'))) { single(); steps.append(Step{Negate}); return; }
        if (take(QLatin1Char('+'))) return single();
        if (take(QLatin1Char('('))) { sum(); understood = take(QLatin1Char(')')) && understood; return; }
        if (take(QLatin1Char('$'))) { steps.append(Step{Time}); return; }
        if (at < text.size() && (text[at].isDigit() || text[at] == u'.')) return number();
        word();
    }
    void number()
    {
        const qsizetype from = at;
        const auto digits = [this] { while (at < text.size() && text[at].isDigit()) ++at; };
        digits();
        if (at < text.size() && text[at] == u'.') { ++at; digits(); }
        if (at < text.size() && text[at].toLower() == u'e') {
            qsizetype after = at + 1;
            if (after < text.size() && (text[after] == u'-' || text[after] == u'+')) ++after;
            if (after < text.size() && text[after].isDigit()) { at = after; digits(); }
        }
        steps.append(Step{Number, QStringView(text).mid(from, at - from).toDouble()});
    }
    void word()
    {
        const qsizetype from = at;
        while (at < text.size() && (text[at].isLetterOrNumber() || text[at] == u'_' || text[at] == u'#')) ++at;
        QString name = text.mid(from, at - from).toLower();
        if (name.startsWith(QLatin1String("#ppt_"))) name = name.mid(5); // as PowerPoint writes them
        static const struct { QLatin1String name; Kind kind; double number; } values[] = {
            {QLatin1String("x"), X, 0}, {QLatin1String("y"), Y, 0}, {QLatin1String("width"), Width, 0}, {QLatin1String("w"), Width, 0}, {QLatin1String("height"), Height, 0},
            {QLatin1String("h"), Height, 0}, {QLatin1String("pi"), Number, M_PI}, {QLatin1String("e"), Number, M_E},
        };
        for (const auto &value : values)
            if (value.name == name) { steps.append(Step{value.kind, value.number}); return; }
        static const struct { QLatin1String name; double (*function)(double); } functions[] = {
            {QLatin1String("abs"), std::fabs}, {QLatin1String("sqrt"), std::sqrt}, {QLatin1String("sin"), std::sin}, {QLatin1String("cos"), std::cos}, {QLatin1String("tan"), std::tan},
            {QLatin1String("atan"), std::atan}, {QLatin1String("acos"), std::acos}, {QLatin1String("asin"), std::asin}, {QLatin1String("exp"), std::exp}, {QLatin1String("log"), std::log},
        };
        understood = understood && take(QLatin1Char('('));
        if (!understood) return;
        sum();
        const bool two = name == QLatin1String("min") || name == QLatin1String("max");
        if (two) {
            understood = understood && take(QLatin1Char(','));
            if (!understood) return;
            sum();
            steps.append(Step{name == QLatin1String("min") ? Minimum : Maximum});
        }
        understood = understood && take(QLatin1Char(')'));
        if (two) return;
        for (const auto &function : functions)
            if (function.name == name) { steps.append(Step{Function1, 0, function.function}); return; }
        understood = false;
    }
};

Formula::Formula(const QString &text)
{
    Reader reader{text.trimmed(), {}};
    if (reader.text.isEmpty()) return;
    reader.sum();
    if (reader.understood && reader.at == reader.text.size()) m_steps = reader.steps;
}

double Formula::value(const Shape &shape, double t) const
{
    QVarLengthArray<double, 16> stack;
    const auto pop = [&stack] { const double top = stack.isEmpty() ? 0 : stack.last(); if (!stack.isEmpty()) stack.removeLast(); return top; };
    for (const Step &step : m_steps) {
        switch (step.kind) {
        case Number: stack.append(step.number); continue;
        case X: stack.append(shape.x); continue;
        case Y: stack.append(shape.y); continue;
        case Width: stack.append(shape.width); continue;
        case Height: stack.append(shape.height); continue;
        case Time: stack.append(t); continue;
        case Negate: stack.append(-pop()); continue;
        case Function1: stack.append(step.function(pop())); continue;
        default: break;
        }
        const double second = pop(), first = pop();
        switch (step.kind) {
        case Add: stack.append(first + second); break;
        case Subtract: stack.append(first - second); break;
        case Multiply: stack.append(first * second); break;
        case Divide: stack.append(second != 0 ? first / second : 0); break;
        case Minimum: stack.append(qMin(first, second)); break;
        default: stack.append(qMax(first, second)); break;
        }
    }
    return pop();
}
