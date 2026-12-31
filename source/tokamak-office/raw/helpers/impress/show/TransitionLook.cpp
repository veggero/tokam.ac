// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#include "TransitionLook.h"

#include <QRandomGenerator>
#include <QtMath>

#include <iterator>

namespace
{
// What a wipe the other way is.
enum Reverse { Same, FlipX, FlipY, Around, Inverted };
constexpr int anySubtype = -1;

struct WipeRow {
    int type;
    int subtype;
    TransitionLook::WipeKind kind;
    float count = 0;
    int turn = 0;
    Reverse reverse = Same;
    bool mirrored = false;
    bool inverted = false;
};

// clang-format off
const WipeRow wipes[] = {
    {1, 2, TransitionLook::Bar, 0, 90, FlipY}, {1, anySubtype, TransitionLook::Bar, 0, 0, FlipX},
    {2, 3, TransitionLook::CornerBox}, {2, 4, TransitionLook::CornerBox, 0, 90}, {2, 5, TransitionLook::CornerBox, 0, 180}, {2, 6, TransitionLook::CornerBox, 0, -90},
    {2, 7, TransitionLook::SideBox, 0, 0, FlipY}, {2, 8, TransitionLook::SideBox, 0, 90, FlipX}, {2, 9, TransitionLook::SideBox, 0, 180, FlipY}, {2, 10, TransitionLook::SideBox, 0, -90, FlipX},
    {3, 12, TransitionLook::FourBoxesOut, 0, 0, Inverted}, {3, anySubtype, TransitionLook::FourBoxesIn, 0, 0, Inverted},
    {4, 14, TransitionLook::BarnDoors, 0, 90, Inverted}, {4, 15, TransitionLook::BarnDoors, 0, 45, Inverted}, {4, 16, TransitionLook::BarnDoors, 0, -45, Inverted}, {4, anySubtype, TransitionLook::BarnDoors, 0, 0, Inverted},
    {5, 4, TransitionLook::Bar, 0, 135, Around}, {5, anySubtype, TransitionLook::Bar, 0, 45, Around},
    {6, 14, TransitionLook::TwoFans, 0, 90}, {6, anySubtype, TransitionLook::TwoFans},
    {7, 18, TransitionLook::DoubleDiamond, 0, 0, Inverted}, {7, anySubtype, TransitionLook::DoubleBarnDoors, 0, 45, Inverted},
    {8, 20, TransitionLook::Vee, 0, 90, FlipX}, {8, 21, TransitionLook::Vee, 0, 180, FlipY}, {8, 22, TransitionLook::Vee, 0, -90, FlipX}, {8, anySubtype, TransitionLook::Vee, 0, 0, FlipY},
    {9, 20, TransitionLook::Vee, 0, 90, FlipX}, {9, 21, TransitionLook::Vee, 0, 180, FlipY}, {9, 22, TransitionLook::Vee, 0, -90, FlipX}, {9, anySubtype, TransitionLook::Vee, 0, 0, FlipY},
    {10, 2, TransitionLook::ZigZag, 5, 90, FlipY}, {10, anySubtype, TransitionLook::ZigZag, 5, 0, FlipX},
    {11, 14, TransitionLook::BarnZigZag, 5, 90, Inverted}, {11, anySubtype, TransitionLook::BarnZigZag, 5, 0, Inverted},
    {12, 26, TransitionLook::Diamond, 0, 0, Inverted}, {12, anySubtype, TransitionLook::Box, 0, 0, Inverted},
    {13, 22, TransitionLook::Figure, 3, 90, Inverted}, {13, 19, TransitionLook::Figure, 3, 180, Inverted}, {13, 20, TransitionLook::Figure, 3, 270, Inverted}, {13, anySubtype, TransitionLook::Figure, 3, 0, Inverted},
    {14, 22, TransitionLook::ArrowHead, 0, 90, Inverted}, {14, 19, TransitionLook::ArrowHead, 0, 180, Inverted}, {14, 20, TransitionLook::ArrowHead, 0, 270, Inverted}, {14, anySubtype, TransitionLook::ArrowHead, 0, 0, Inverted},
    {15, 19, TransitionLook::Figure, 5, 180, Inverted}, {15, anySubtype, TransitionLook::Figure, 5, 0, Inverted},
    {16, 14, TransitionLook::Figure, 6, 90, Inverted}, {16, anySubtype, TransitionLook::Figure, 6, 0, Inverted},
    {17, 14, TransitionLook::Oval, 0, 0, Inverted}, {17, 13, TransitionLook::Oval, 0, 90, Inverted}, {17, anySubtype, TransitionLook::Circle, 0, 0, Inverted},
    {18, 13, TransitionLook::Eye, 0, 90, Inverted}, {18, anySubtype, TransitionLook::Eye, 0, 0, Inverted},
    {19, anySubtype, TransitionLook::RoundBox, 0, 0, Inverted},
    {20, 29, TransitionLook::Star, 5, 0, Inverted}, {20, 30, TransitionLook::Star, 6, 0, Inverted}, {20, anySubtype, TransitionLook::Star, 4, 0, Inverted},
    {21, 9, TransitionLook::Dissolve, 320}, {21, 32, TransitionLook::Keyhole, 0, 0, Inverted},
    {22, 34, TransitionLook::Clock, 1, 90, Around}, {22, 35, TransitionLook::Clock, 1, 180, Around}, {22, 36, TransitionLook::Clock, 1, 270, Around}, {22, anySubtype, TransitionLook::Clock, 1, 0, FlipX},
    {23, 107, TransitionLook::Clock, 1, 0, FlipX}, {23, 38, TransitionLook::Clock, 2, -90, FlipY}, {23, 105, TransitionLook::Clock, 3, 0, FlipX}, {23, 39, TransitionLook::Clock, 4, 0, FlipX},
    {23, 106, TransitionLook::Clock, 8, 0, FlipX}, {23, anySubtype, TransitionLook::Clock, 2, 0, FlipX},
    {24, 40, TransitionLook::SideSweep, 0, 0, Inverted}, {24, 41, TransitionLook::SideSweep, 0, 90, Inverted}, {24, 42, TransitionLook::SideSweep, 0, 180, Inverted}, {24, 43, TransitionLook::SideSweep, 0, 270, Inverted},
    {24, 45, TransitionLook::CornerSweep, 0, 180, Inverted, true}, {24, 46, TransitionLook::CornerSweep, 0, 180, Inverted}, {24, 47, TransitionLook::CornerSweep, 0, 0, Inverted, true}, {24, anySubtype, TransitionLook::CornerSweep, 0, 0, Inverted},
    {25, 49, TransitionLook::Fan, 0, 90, FlipX}, {25, 50, TransitionLook::SideFan, 0, 180, FlipY}, {25, 22, TransitionLook::SideFan, 0, -90, FlipX}, {25, 52, TransitionLook::SideFan, 0, 0, FlipY},
    {25, 20, TransitionLook::SideFan, 0, 90, FlipX}, {25, anySubtype, TransitionLook::Fan, 0, 0, FlipY},
    {26, 55, TransitionLook::TwoFans, 0, 90, Inverted}, {26, 56, TransitionLook::TwoFans, 0, 0, Inverted, false, true}, {26, 57, TransitionLook::TwoFans, 0, 90, Inverted, false, true}, {26, anySubtype, TransitionLook::TwoFans, 0, 0, Inverted},
    {27, 59, TransitionLook::SameSweeps, 0, -90, Inverted}, {27, 60, TransitionLook::FacingSweeps, 0, 0, Inverted}, {27, 61, TransitionLook::FacingSweeps, 0, -90, Inverted},
    {27, 62, TransitionLook::CornerSweeps, 0, 0, Inverted}, {27, 63, TransitionLook::CornerSweeps, 0, -90, Inverted}, {27, anySubtype, TransitionLook::SameSweeps, 0, 0, Inverted},
    {28, 20, TransitionLook::SideFan, 0, 90, FlipX}, {28, 52, TransitionLook::SideFan, 0, 0, FlipY}, {28, 22, TransitionLook::SideFan, 0, -90, FlipX}, {28, anySubtype, TransitionLook::SideFan, 0, 180, FlipY},
    {29, 21, TransitionLook::SideFan, 0, 0, FlipY}, {29, 13, TransitionLook::FacingSweeps, 0, 0, FlipX}, {29, 14, TransitionLook::FacingSweeps, 0, -90, FlipY}, {29, anySubtype, TransitionLook::SideSweep, 0, 270, FlipX},
    {30, 109, TransitionLook::Snake, 8, -90, Around, true}, {30, 65, TransitionLook::DiagonalSnake, 8, 0, Around}, {30, 66, TransitionLook::DiagonalSnake, 8, 0, Around, true},
    {30, 67, TransitionLook::DiagonalSnake, 8, 180, Around}, {30, 68, TransitionLook::DiagonalSnake, 8, 180, Around, true}, {30, anySubtype, TransitionLook::Snake, 8, 0, Around},
    {31, 70, TransitionLook::Spiral, 8, 90, Inverted}, {31, 71, TransitionLook::Spiral, 8, 180, Inverted}, {31, 72, TransitionLook::Spiral, 8, 270, Inverted},
    {31, 73, TransitionLook::Spiral, 8, 90, Inverted, true}, {31, 74, TransitionLook::Spiral, 8, 180, Inverted, true}, {31, 75, TransitionLook::Spiral, 8, 270, Inverted, true}, {31, 76, TransitionLook::Spiral, 8, 0, Inverted, true},
    {31, anySubtype, TransitionLook::Spiral, 8, 0, Inverted},
    {32, 77, TransitionLook::SameSnakes, 8}, {32, 78, TransitionLook::SameSnakes, 8, 180}, {32, 81, TransitionLook::SameSnakes, 8, -90}, {32, 82, TransitionLook::SameSnakes, 8, 90},
    {32, 80, TransitionLook::FacingSnakes, 8, 0, Same, true}, {32, 83, TransitionLook::FacingSnakes, 8, -90, Same, true}, {32, 84, TransitionLook::FacingSnakes, 8, -90},
    {32, 85, TransitionLook::DiagonalSnakes, 8}, {32, 86, TransitionLook::DiagonalSnakes, 8, 0, Same, true}, {32, anySubtype, TransitionLook::FacingSnakes, 8},
    {33, 87, TransitionLook::TwoBoxSnakes, 8, 90}, {33, 88, TransitionLook::TwoBoxSnakes, 8, -90}, {33, 90, TransitionLook::TwoBoxSnakes, 8, 180},
    {33, 91, TransitionLook::FourBoxSnakes, 8, 90}, {33, 92, TransitionLook::FourBoxSnakes, 8}, {33, anySubtype, TransitionLook::TwoBoxSnakes, 8},
    {34, 94, TransitionLook::Waterfall, 11, 0, Around, true}, {34, 95, TransitionLook::Waterfall, 11, -90, Around, true}, {34, 96, TransitionLook::Waterfall, 11, 90, Around}, {34, anySubtype, TransitionLook::Waterfall, 11, 0, Around},
    {38, 14, TransitionLook::RandomBars, 128, 90}, {38, anySubtype, TransitionLook::RandomBars, 128},
    {39, 19, TransitionLook::Checkerboard, 10, 90, FlipY}, {39, anySubtype, TransitionLook::Checkerboard, 10, 0, FlipX},
    {40, anySubtype, TransitionLook::Dissolve, 9},
    {41, 14, TransitionLook::Blinds, 6, 90, FlipY}, {41, anySubtype, TransitionLook::Blinds, 6, 0, FlipX},
};

// MISCSHAPEWIPE's subtypes: LibreOffice keeps its transitions with depth there.
const struct { int subtype; TransitionLook::SpaceKind kind; float count; bool eased; } depths[] = {
    {108, TransitionLook::TileFlip, 0, false}, {12, TransitionLook::Cube, 0, true}, {27, TransitionLook::Circles, 6, false}, {55, TransitionLook::Helix, 20, false},
    {11, TransitionLook::InsideCube, 0, true}, {1, TransitionLook::Fall, 0, false}, {2, TransitionLook::TurnAround, 0, true}, {3, TransitionLook::Iris, 0, false},
    {4, TransitionLook::TurnDown, 0, true}, {5, TransitionLook::Rochade, 0, true}, {6, TransitionLook::Prisms, 6, true}, {7, TransitionLook::LyingPrisms, 6, true},
    {8, TransitionLook::Noise, 0, false}, {13, TransitionLook::Vortex, 0, false}, {14, TransitionLook::Ripple, 0, false}, {26, TransitionLook::Glitter, 0, false}, {31, TransitionLook::Honeycomb, 0, false},
};
// clang-format on

// Which way something that comes from there goes, y down.
QPointF wayFrom(int subtype)
{
    switch (subtype) {
    case 98: return {0, 1};
    case 99: return {-1, 0};
    case 100: return {0, -1};
    case 116: return {1, 1};
    case 117: return {-1, 1};
    case 118: return {1, -1};
    case 119: return {-1, -1};
    default: return {1, 0};
    }
}
}

QString TransitionLook::shader() const
{
    static const QLatin1String names[] = {QLatin1String("slide"), QLatin1String("wipe"), QLatin1String("slide"), QLatin1String("space")};
    return QStringLiteral("qrc:/qt/qml/Office/resources/shaders/%1.frag.qsb").arg(names[family]);
}

TransitionLook TransitionLook::of(int type, int subtype, bool forward, const QColor &color)
{
    TransitionLook made;
    if (type <= 0) return made;
    if (color.isValid()) made.tint = color;
    const auto slide = [&made](SlideKind kind, bool eased = false) {
        made.family = Slide;
        made.look = QVector4D(float(kind), 0, 0, 0);
        made.eased = eased;
        return made;
    };
    const auto space = [&made](SpaceKind kind, float count, bool eased) {
        made.family = Space;
        made.look = QVector4D(float(kind), count, 0, 0);
        made.eased = eased;
        return made;
    };

    switch (type) {
    case 1: // BARWIPE: "cut through black" is one of its subtypes
        if (subtype == 104) return slide(CutThrough);
        break;
    case 21: // MISCSHAPEWIPE
        for (const auto &row : depths)
            if (row.subtype == subtype) return space(row.kind, row.count, row.eased);
        break;
    case 35: // PUSHWIPE
        if (subtype == 110 || subtype == 111) {
            made.way = subtype == 110 ? QPointF(forward ? 1 : -1, 0) : QPointF(0, forward ? 1 : -1);
            slide(Comb, true);
            made.look.setY(24);
            return made;
        }
        made.way = wayFrom(subtype);
        return slide(Push, true);
    case 36: // SLIDEWIPE
        made.way = wayFrom(subtype);
        return slide(forward ? Cover : Uncover, true);
    case 37: // FADE
        return slide(subtype == 104 ? FadeThrough : subtype == 102 ? FadeTo : subtype == 103 ? FadeFrom : Fade);
    case 42: { // RANDOM
        const auto random = QRandomGenerator::global();
        const int pick = random->bounded(int(std::size(depths)) + 24);
        if (pick < int(std::size(depths))) return of(21, depths[pick].subtype, true, color);
        static const int plain[][2] = {{1, 1}, {1, 2}, {4, 13}, {12, 25}, {12, 26}, {17, 27}, {22, 33}, {25, 48}, {34, 95}, {35, 97}, {35, 98}, {35, 99}, {35, 100}, {36, 97}, {36, 98}, {36, 99},
                                       {36, 100}, {37, 101}, {39, 108}, {40, 0}, {41, 13}, {41, 14}, {35, 110}, {38, 13}};
        const auto &chosen = plain[pick - int(std::size(depths))];
        return of(chosen[0], chosen[1], true, color);
    }
    case 43: return space(Newsflash, 0, false); // ZOOM
    }

    for (const WipeRow &row : wipes) {
        if (row.type != type || (row.subtype != subtype && row.subtype != anySubtype)) continue;
        int flags = row.inverted ? 4 : 0, turn = row.turn;
        // Mirrored and then turned is turned the other way and then mirrored.
        if (row.mirrored) {
            flags ^= 1;
            turn = -turn;
        }
        if (!forward) flags ^= row.reverse == FlipX ? 1 : row.reverse == FlipY ? 2 : row.reverse == Around ? 3 : row.reverse == Inverted ? 4 : 0;
        made.family = Wipe;
        made.look = QVector4D(float(row.kind), row.count, float(qDegreesToRadians(double(turn))), float(flags));
        return made;
    }
    return slide(Fade);
}

TransitionLook TransitionLooks::of(const QVariantMap &transition) const
{
    const QVariant given = transition.value(QStringLiteral("color"));
    const QColor color = given.typeId() == QMetaType::QString || given.typeId() == QMetaType::QColor ? given.value<QColor>()
        : given.isValid() ? QColor::fromRgb(QRgb(given.toUInt() | 0xff000000u)) : QColor();
    return TransitionLook::of(transition.value(QStringLiteral("type")).toInt(), transition.value(QStringLiteral("subtype")).toInt(),
                              transition.value(QStringLiteral("direction"), true).toBool(), color);
}
