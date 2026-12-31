// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#pragma once

#include <QColor>
#include <QPointF>
#include <QVariantMap>
#include <QVector4D>
#include <QtQml/qqmlregistration.h>

// How one of LibreOffice's transitions is drawn: which shader of resources/shaders/, and what it is told.
class TransitionLook
{
    Q_GADGET
    QML_VALUE_TYPE(transitionLook)
    Q_PROPERTY(int family MEMBER family)
    Q_PROPERTY(QString shader READ shader)
    Q_PROPERTY(QVector4D look MEMBER look)
    Q_PROPERTY(QPointF way MEMBER way)
    Q_PROPERTY(QColor tint MEMBER tint)
    // Whether it starts and ends slowly: what moves does, what is uncovered goes on at its pace.
    Q_PROPERTY(bool eased MEMBER eased)

public:
    enum Family { Cut, Wipe, Slide, Space };
    Q_ENUM(Family)
    // The cases of wipes.glsl.
    enum WipeKind {
        Bar, Blinds, CornerBox, SideBox, FourBoxesIn, FourBoxesOut, BarnDoors, DoubleBarnDoors, Box, Diamond, DoubleDiamond, Vee, Waterfall, Clock, Fan, SideFan, TwoFans,
        SideSweep, CornerSweep, SameSweeps, FacingSweeps, Circle, Oval, Eye, RoundBox, Figure, Star, ArrowHead, ZigZag, BarnZigZag, Snake, DiagonalSnake, Spiral,
        SameSnakes, FacingSnakes, DiagonalSnakes, TwoBoxSnakes, FourBoxSnakes, CornerSweeps, RandomBars, Checkerboard, Dissolve, Heart, Keyhole
    };
    // The cases of slide.frag.
    enum SlideKind { Fade, FadeThrough, CutThrough, Push, Cover, Uncover, Comb, FadeTo, FadeFrom };
    // The cases of space.frag.
    enum SpaceKind { Cube, InsideCube, TurnAround, Fall, TurnDown, Rochade, TileFlip, Helix, Circles, Prisms, LyingPrisms, Iris, Noise, Vortex, Ripple, Glitter, Honeycomb, Newsflash };

    // `type` and `subtype` are com.sun.star.animations.TransitionType's and TransitionSubType's.
    static TransitionLook of(int type, int subtype, bool forward, const QColor &color);
    QString shader() const;

    int family = Cut;
    QVector4D look; // kind, count, turn in radians, 1 mirrored + 2 upside down + 4 from the outside in
    QPointF way;
    QColor tint = Qt::black;
    bool eased = false;
};

class TransitionLooks : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

public:
    using QObject::QObject;
    // Of { type, subtype, direction, color }, as LibreOffice numbers them. The "random" one is another each time.
    Q_INVOKABLE TransitionLook of(const QVariantMap &transition) const;
};
