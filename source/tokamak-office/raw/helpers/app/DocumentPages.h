// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#pragma once

#include "engine/OfficeDocument.h"

#include <QPageRanges>
#include <QPointer>
#include <QTemporaryDir>
#include <QWindow>
#include <memory>

class QPrinter;

// A document as it comes out on paper: the PDF LibreOffice makes of it, shown
// before printing, sent to the printer, or drawn as pictures.
class DocumentPages : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(OfficeDocument *document MEMBER m_document NOTIFY documentChanged REQUIRED)
    // Whether LibreOffice, or the drawing of pictures, is at it.
    Q_PROPERTY(bool busy READ busy NOTIFY busyChanged)
    // Whether what draws a page as SVG is installed.
    Q_PROPERTY(bool drawsSvg READ drawsSvg CONSTANT)

public:
    using QObject::QObject;

    bool busy() const { return m_busy; }
    static bool drawsSvg();
    // The document as it is now in a file of its name, as "pdf" or, with "", of its own kind,
    // there until the next one is made: `done(file, error)`.
    Q_INVOKABLE void make(const QString &format, const QJSValue &done);
    // The system's print dialog in front of `over`, then the pages chosen to the printer.
    // `current` is the page on show, from 1, or 0 where there is no such thing.
    Q_INVOKABLE void print(QWindow *over, int current);
    // Pages as pictures of `dpi` dots an inch, "png", "jpg" or "svg": a single one to `file`, several
    // beside it with their numbers. `pages` is as people write it ("1-3, 5"), empty for all.
    Q_INVOKABLE void savePictures(const QUrl &file, const QString &format, int dpi, const QString &pages);
    // LibreOffice's options for a PDF from { Name: value }.
    Q_INVOKABLE static QString pdfOptions(const QVariantMap &options);

Q_SIGNALS:
    void documentChanged();
    void busyChanged();

private:
    static QPageRanges ranges(const QString &pages);
    void setBusy(bool busy);
    // Its path, or why there is none.
    void makeWith(const QString &format, const QString &options, std::function<void(const QString &path, const QString &error)> done);
    void send(const QString &path, QPrinter *printer, int count);

    QPointer<OfficeDocument> m_document;
    bool m_busy = false;
    std::unique_ptr<QTemporaryDir> m_folder;
    int m_made = 0;
};
