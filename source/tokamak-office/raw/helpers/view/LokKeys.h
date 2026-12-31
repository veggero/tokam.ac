// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#pragma once

#include <Qt>

// Qt's keys as LibreOffice numbers them (com.sun.star.awt.Key, and vcl's modifiers).
namespace LokKeys
{
inline int modifiers(Qt::KeyboardModifiers held)
{
    return (held & Qt::ShiftModifier ? 0x1000 : 0) | (held & Qt::ControlModifier ? 0x2000 : 0) | (held & Qt::AltModifier ? 0x4000 : 0);
}

inline int buttons(Qt::MouseButtons held)
{
    return (held & Qt::LeftButton ? 1 : 0) | (held & Qt::MiddleButton ? 2 : 0) | (held & Qt::RightButton ? 4 : 0);
}

inline int key(int key)
{
    if (key >= Qt::Key_0 && key <= Qt::Key_9) return 256 + key - Qt::Key_0;
    if (key >= Qt::Key_A && key <= Qt::Key_Z) return 512 + key - Qt::Key_A;
    if (key >= Qt::Key_F1 && key <= Qt::Key_F26) return 768 + key - Qt::Key_F1;
    switch (key) {
    case Qt::Key_Down: return 1024;
    case Qt::Key_Up: return 1025;
    case Qt::Key_Left: return 1026;
    case Qt::Key_Right: return 1027;
    case Qt::Key_Home: return 1028;
    case Qt::Key_End: return 1029;
    case Qt::Key_PageUp: return 1030;
    case Qt::Key_PageDown: return 1031;
    case Qt::Key_Return:
    case Qt::Key_Enter: return 1280;
    case Qt::Key_Escape: return 1281;
    case Qt::Key_Tab:
    case Qt::Key_Backtab: return 1282;
    case Qt::Key_Backspace: return 1283;
    case Qt::Key_Space: return 1284;
    case Qt::Key_Insert: return 1285;
    case Qt::Key_Delete: return 1286;
    case Qt::Key_Plus: return 1287;
    case Qt::Key_Minus: return 1288;
    case Qt::Key_Asterisk: return 1289;
    case Qt::Key_Slash: return 1290;
    case Qt::Key_Period: return 1291;
    case Qt::Key_Comma: return 1292;
    case Qt::Key_Less: return 1293;
    case Qt::Key_Greater: return 1294;
    case Qt::Key_Equal: return 1295;
    case Qt::Key_AsciiTilde: return 1310;
    case Qt::Key_QuoteLeft: return 1311;
    case Qt::Key_BracketLeft: return 1315;
    case Qt::Key_BracketRight: return 1316;
    case Qt::Key_Semicolon: return 1317;
    case Qt::Key_Apostrophe: return 1318;
    case Qt::Key_BraceRight: return 1319;
    case Qt::Key_NumberSign: return 191;
    case Qt::Key_Colon: return 1320;
    default: return 0;
    }
}
}
