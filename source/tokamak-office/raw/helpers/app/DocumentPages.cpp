// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#include "DocumentPages.h"
#include "AsideFolder.h"
#include "Places.h"
#include "engine/FileFormats.h"
#include "shell/AppNotifier.h"

#include <KLocalizedString>
#include <QDir>
#include <QFutureWatcher>
#include <QJSEngine>
#include <QJsonDocument>
#include <QJsonObject>
#include <QLineEdit>
#include <QPainter>
#include <QPdfDocument>
#include <QPrintDialog>
#include <QPrintEngine>
#include <QPrinter>
#include <QProcess>
#include <QStandardPaths>
#include <QtConcurrentRun>

bool DocumentPages::drawsSvg() { return !QStandardPaths::findExecutable(QStringLiteral("pdftocairo")).isEmpty(); }

QPageRanges DocumentPages::ranges(const QString &pages)
{
    QString plain = pages;
    plain.remove(QLatin1Char(' ')).replace(QChar(0x2013), QLatin1Char('-')).replace(QLatin1Char(';'), QLatin1Char(','));
    return QPageRanges::fromString(plain);
}

QString DocumentPages::pdfOptions(const QVariantMap &options)
{
    QJsonObject object;
    for (auto it = options.cbegin(); it != options.cend(); ++it) {
        const bool boolean = it->typeId() == QMetaType::Bool, text = it->typeId() == QMetaType::QString;
        object.insert(it.key(), QJsonObject{{QStringLiteral("type"), boolean ? QStringLiteral("boolean") : text ? QStringLiteral("string") : QStringLiteral("long")},
                                            {QStringLiteral("value"), it->toString()}});
    }
    return QString::fromUtf8(QJsonDocument(object).toJson(QJsonDocument::Compact));
}

void DocumentPages::setBusy(bool busy)
{
    if (m_busy == busy) return;
    m_busy = busy;
    Q_EMIT busyChanged();
}

void DocumentPages::makeWith(const QString &format, const QString &options, std::function<void(const QString &, const QString &)> done)
{
    if (!m_document || m_busy) return;
    setBusy(true);
    if (!m_folder) m_folder = asideFolder();
    // Another folder each time: one still shown is read again.
    QDir folder(m_folder->filePath(QString::number(m_made)));
    folder.removeRecursively();
    folder.setPath(m_folder->filePath(QString::number(++m_made)));
    folder.mkpath(QStringLiteral("."));
    QString name = m_document->name();
    const QString path = folder.filePath(name.replace(QLatin1Char('/'), QLatin1Char('-')) + QLatin1Char('.') + format);
    m_document->writeCopy(QUrl::fromLocalFile(path), format, options, [this, guard = QPointer(this), path, done = std::move(done)](const QString &error) {
        if (!guard) return;
        setBusy(false);
        done(path, error);
    });
}

void DocumentPages::make(const QString &format, const QJSValue &done)
{
    makeWith(format.isEmpty() ? FileFormats::ownExtension(m_document->kind()) : format, {}, [done](const QString &path, const QString &error) {
        done.call({QJSValue(QUrl::fromLocalFile(path).toString(QUrl::FullyEncoded)), QJSValue(error)});
    });
}

// ---- to the printer

void DocumentPages::print(QWindow *over, int current)
{
    makeWith(QStringLiteral("pdf"), {}, [this, over = QPointer(over), current](const QString &path, const QString &error) {
        if (!error.isEmpty()) {
            AppNotifier::instance()->post(AppNotifier::Error, i18n("Could not prepare “%1” for printing", m_document->name()), error, {}, m_document);
            return;
        }
        QPdfDocument pdf;
        pdf.load(path);
        const int count = std::max(1, pdf.pageCount());
        const QSizeF size = pdf.pagePointSize(0);

        auto printer = std::make_shared<QPrinter>(QPrinter::HighResolution);
        printer->setDocName(m_document->name());
        printer->setPageSize(QPageSize(size.width() > size.height() ? size.transposed() : size, QPageSize::Point));
        printer->setPageOrientation(size.width() > size.height() ? QPageLayout::Landscape : QPageLayout::Portrait);
        auto *dialog = new QPrintDialog(printer.get());
        dialog->setAttribute(Qt::WA_DeleteOnClose);
        dialog->setOptions(QPrintDialog::PrintToFile | QPrintDialog::PrintPageRange | QPrintDialog::PrintCollateCopies | QPrintDialog::PrintShowPageSize);
        dialog->setOption(QPrintDialog::PrintCurrentPage, current > 0);
        dialog->setMinMax(1, count);
        dialog->setFromTo(1, count);
        dialog->setPrintRange(QPrintDialog::AllPages);
        // Qt's own offer is a folder only, on Wayland.
        if (auto *file = dialog->findChild<QLineEdit *>(QStringLiteral("filename"))) {
            const QUrl own = m_document->file();
            const QString folder = own.isLocalFile() ? QFileInfo(own.toLocalFile()).path() : QStandardPaths::writableLocation(QStandardPaths::DocumentsLocation);
            file->setText(folder + QLatin1Char('/') + m_document->name() + QLatin1String(".pdf"));
        }
        dialog->winId();
        dialog->windowHandle()->setTransientParent(over);
        dialog->setWindowModality(Qt::WindowModal);
        connect(dialog, &QDialog::accepted, this, [this, dialog, printer, path, current, count] {
            if (dialog->printRange() == QPrintDialog::CurrentPage) printer->setPageRanges(QPageRanges::fromString(QString::number(current)));
            send(path, printer.get(), count);
        });
        // The printer goes with the last who knows it.
        connect(dialog, &QObject::destroyed, this, [printer] {});
        dialog->open();
    });
}

void DocumentPages::send(const QString &path, QPrinter *printer, int count)
{
    const QString name = m_document->name();
    QString pages = printer->pageRanges().toString();
    // The dialog's own list of what was set for the printer (pages a sheet, borders…), a name and a value in turn.
    constexpr auto cupsOptions = QPrintEngine::PrintEnginePropertyKey(0xfe00);
    const QStringList more = printer->printEngine()->property(cupsOptions).toStringList();
    if (!printer->outputFileName().isEmpty()) {
        const QString file = printer->outputFileName();
        if (const qsizetype set = more.indexOf(QLatin1String("page-set")); set >= 0 && more.value(set + 1) != QLatin1String("all")) {
            QStringList chosen;
            for (int page = more.value(set + 1) == QLatin1String("even") ? 2 : 1; page <= count; page += 2)
                if (pages.isEmpty() || printer->pageRanges().contains(page)) chosen << QString::number(page);
            pages = chosen.join(QLatin1Char(','));
        }
        makeWith(QStringLiteral("pdf"), pages.isEmpty() ? QString() : pdfOptions({{QStringLiteral("PageRange"), pages}}), [this, file, name](const QString &made, const QString &error) {
            QFile::remove(file);
            if (error.isEmpty() && QFile::copy(made, file)) AppNotifier::instance()->written(i18n("Printed “%1” to a file", name), file, m_document, true);
            else AppNotifier::instance()->post(AppNotifier::Error, i18n("Could not print “%1” to a file", name), Places::whyNotSaved(file, error), {}, m_document);
        });
        return;
    }

    // CUPS prints PDF as it is: nothing is lost drawing it again.
    QStringList arguments{QStringLiteral("-t"), name, QStringLiteral("-n"), QString::number(printer->copyCount())};
    if (!printer->printerName().isEmpty()) arguments << QStringLiteral("-d") << printer->printerName();
    if (!pages.isEmpty()) arguments << QStringLiteral("-P") << pages;
    const auto option = [&arguments](const QString &text) { arguments << QStringLiteral("-o") << text; };
    option(QStringLiteral("collate=%1").arg(printer->collateCopies() ? QStringLiteral("true") : QStringLiteral("false")));
    option(QStringLiteral("media=%1").arg(printer->pageLayout().pageSize().key()));
    option(printer->duplex() == QPrinter::DuplexLongSide ? QStringLiteral("sides=two-sided-long-edge")
         : printer->duplex() == QPrinter::DuplexShortSide ? QStringLiteral("sides=two-sided-short-edge") : QStringLiteral("sides=one-sided"));
    if (printer->colorMode() == QPrinter::GrayScale) option(QStringLiteral("print-color-mode=monochrome"));
    if (printer->pageOrder() == QPrinter::LastPageFirst) option(QStringLiteral("outputorder=reverse"));
    for (qsizetype i = 0; i + 1 < more.size(); i += 2) option(more.at(i) + QLatin1Char('=') + more.at(i + 1));
    arguments << QStringLiteral("--") << path;

    auto *lp = new QProcess(this);
    const auto failed = [this, name](const QString &why) { AppNotifier::instance()->post(AppNotifier::Error, i18n("Could not print “%1”", name), why, {}, m_document); };
    connect(lp, &QProcess::errorOccurred, this, [lp, failed] {
        if (lp->error() == QProcess::FailedToStart) failed(i18n("CUPS's “lp” command is not installed."));
        lp->deleteLater();
    });
    connect(lp, &QProcess::finished, this, [this, lp, failed, name, to = printer->printerName()](int code) {
        lp->deleteLater();
        if (code != 0) return failed(QString::fromLocal8Bit(lp->readAllStandardError()).trimmed());
        AppNotifier::instance()->post(AppNotifier::Info, i18n("Printing “%1”", name), to.isEmpty() ? QString() : i18n("Sent to %1.", to), {}, m_document);
    });
    lp->start(QStringLiteral("lp"), arguments);
}

// ---- as pictures

void DocumentPages::savePictures(const QUrl &file, const QString &format, int dpi, const QString &pages)
{
    // A slide's number counts the hidden ones.
    makeWith(QStringLiteral("pdf"), pdfOptions({{QStringLiteral("ExportHiddenSlides"), true}}), [this, file, format, dpi, pages](const QString &path, const QString &error) {
        const QString name = file.fileName();
        const auto failed = [this, name](const QString &why) { AppNotifier::instance()->post(AppNotifier::Error, i18n("Could not export “%1”", name), why, {}, m_document); };
        if (!error.isEmpty()) return failed(error);
        if (!file.isLocalFile()) return failed(i18n("Pictures can only be written on this computer."));
        setBusy(true);
        struct Result {
            QStringList files;
            QString error;
        };
        const QFileInfo target(file.toLocalFile());
        const QPageRanges range = ranges(pages);
        auto *watcher = new QFutureWatcher<Result>(this);
        connect(watcher, &QFutureWatcher<Result>::finished, this, [this, watcher, failed] {
            watcher->deleteLater();
            setBusy(false);
            const Result result = watcher->result();
            if (!result.error.isEmpty()) return failed(result.error);
            AppNotifier::instance()->written(result.files.size() == 1 ? i18n("Exported “%1”", QFileInfo(result.files.first()).fileName())
                                                                      : i18np("Exported %1 picture", "Exported %1 pictures", result.files.size()),
                                             result.files.first(), m_document, result.files.size() == 1);
        });
        watcher->setFuture(QtConcurrent::run([path, target, format, dpi, range] {
            Result result;
            QPdfDocument pdf;
            pdf.load(path);
            QList<int> wanted;
            for (int page = 0; page < pdf.pageCount(); ++page)
                if (range.isEmpty() || range.contains(page + 1)) wanted << page;
            if (wanted.isEmpty()) result.error = i18np("There is only one page.", "There are only %1 pages.", pdf.pageCount());
            const auto digits = int(QString::number(pdf.pageCount()).size());
            for (const int page : std::as_const(wanted)) {
                const QString number = wanted.size() == 1 ? QString() : QStringLiteral("-%1").arg(page + 1, digits, 10, QLatin1Char('0'));
                const QString to = target.path() + QLatin1Char('/') + target.completeBaseName() + number + QLatin1Char('.') + format;
                bool written = false;
                if (format == QLatin1String("svg")) {
                    const QString one = QString::number(page + 1);
                    written = QProcess::execute(QStringLiteral("pdftocairo"), {QStringLiteral("-svg"), QStringLiteral("-f"), one, QStringLiteral("-l"), one, path, to}) == 0;
                } else {
                    QImage picture((pdf.pagePointSize(page) * dpi / 72.0).toSize(), QImage::Format_RGB32);
                    picture.fill(Qt::white);
                    QPainter(&picture).drawImage(0, 0, pdf.render(page, picture.size()));
                    picture.setDotsPerMeterX(qRound(dpi / 0.0254));
                    picture.setDotsPerMeterY(qRound(dpi / 0.0254));
                    written = picture.save(to, nullptr, format == QLatin1String("jpg") ? 92 : -1);
                }
                if (!written) {
                    result.error = Places::whyNotSaved(to, {});
                    break;
                }
                result.files << to;
            }
            return result;
        }));
    });
}
