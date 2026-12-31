// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#pragma once

#include <QByteArray>
#include <QCborArray>
#include <QCborValue>
#include <QtEndian>

// What the window and a document's engine say to each other. A message is a CBOR
// array, its first element one of the numbers below, sent after its length in
// four bytes. Lengths and positions are in twips, as LibreOffice counts them.
namespace Protocol
{
// To the engine. `id` is a number the answer carries back in Reply.
enum Request : int {
    Open, // url, load options, options for rendering (JSON)
    Key, // window, type, character, key code (LibreOffice's); window 0 is the document
    Mouse, // window, type, x, y, clicks, buttons, modifiers
    TextInput, // window, type, text
    RemoveText, // window, before, after
    Uno, // command, arguments (JSON), tell when finished
    SelectText, // type, x, y
    SelectGraphic, // type, x, y
    ResetSelection,
    CommandValues, // id, command
    SelectedText, // id, MIME type
    SelectionKind, // id
    Copy, // id, [MIME type]; none for all it offers. Answers [[type, bytes]]
    SetClipboard, // [[type, bytes]]
    Paste, // MIME type, bytes
    DialogEvent, // window, JSON
    CloseWindow, // window
    ResizeWindow, // window, width, height
    PaintWindow, // id, window, x, y, width, height, scale. Answers bytes
    PaintTile, // slot, stamp, part, mode, x, y, width, height in twips
    PaintPart, // id, part, mode, width, height in pixels, its size in twips where it is not that of the document as it is seen now. Answers [width, height, bytes]
    SetPart, // part
    SelectPart, // part, 0 off 1 on 2 toggle
    MoveParts, // position, duplicate
    SetPartMode, // mode
    ClientZoom, // tile width and height in pixels, in twips
    VisibleArea, // x, y, width, height
    SaveAs, // id, url, format, options. Answers "" or what went wrong
    Password, // text, or null to give up
    PresentationInfo, // id
    RenderSlide, // id, hash, number, width, height. Answers [width, height, [[bitmap, JSON, bytes, x, y, width, height]]], each cut to what is in it
    EndSlideshow,
    CompleteFunction, // name
    FormEvent, // JSON
    ContentControlEvent, // JSON
    ViewOption, // name, value
    RenderFont, // id, family, text, width, height
    TrimMemory, // how much
    CallScript, // id, "file.function" of engine/scripts/, arguments (JSON). Answers [JSON, what went wrong]
    Quit,
    Thumbnail, // id, width, height. Answers [width, height, bytes]
    FileChosen, // question, [URL] or none, filter
};

// From the engine.
enum Event : int {
    Ready, // version
    Loaded, // document type
    LoadFailed, // what went wrong
    Callback, // LOK callback type, payload
    Reply, // id, value
    TileDone, // slot, stamp
    Info, // map: parts, part, names, hashes, width, height, pages, mode
    PasswordAsked, // whether only changing it needs one
    FileAsked, // map: id, folder, save, several, title, name, start, filters, filter
};

// A tile is square; the shared memory is a row of slots of one tile each.
constexpr int tileSize = 512;
constexpr qsizetype tileBytes = qsizetype(tileSize) * tileSize * 4;
constexpr int tileSlots = 24;

inline QByteArray frame(const QCborArray &message)
{
    const QByteArray body = QCborValue(message).toCbor();
    QByteArray out(4, Qt::Uninitialized);
    qToLittleEndian<quint32>(quint32(body.size()), out.data());
    return out + body;
}

// Takes the first whole message out of `buffer`; false while there is none.
inline bool take(QByteArray &buffer, QCborArray &message)
{
    if (buffer.size() < 4) return false;
    const auto length = qsizetype(qFromLittleEndian<quint32>(buffer.constData()));
    if (buffer.size() < 4 + length) return false;
    message = QCborValue::fromCbor(buffer.constData() + 4, length).toArray();
    buffer.remove(0, 4 + length);
    return true;
}
}
