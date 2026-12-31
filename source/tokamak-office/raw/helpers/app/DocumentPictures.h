// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#pragma once

#include "engine/OfficeDocument.h"

#include <QQuickAsyncImageProvider>

// The first page of a document, small, for its card: "image://documents/<url, percent-encoded>?<stamp>".
// What the engine drew the last time the file was open here, or else the picture the file has in itself.
class DocumentPictures : public QQuickAsyncImageProvider
{
public:
    QQuickImageResponse *requestImageResponse(const QString &id, const QSize &size) override;

    // Asks the engine for one of `document`, kept for the file it has at `file`.
    static void take(OfficeDocument *document, const QUrl &file);
    static void forget(const QUrl &file);
    // As drawn now, to `done`; null when the engine cannot.
    static void draw(OfficeDocument *document, const QSize &size, std::function<void(const QImage &)> done);
    // The picture inside an ODF or OOXML file, null when it has none.
    static QImage inside(const QString &path);
};

// The address of a document's picture, which changes with the file.
class DocumentPicture : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

public:
    using QObject::QObject;
    Q_INVOKABLE static QUrl of(const QUrl &file);
};
