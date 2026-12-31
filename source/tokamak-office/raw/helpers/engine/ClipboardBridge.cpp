// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#include "ClipboardBridge.h"
#include "OfficeDocument.h"
#include "Protocol.h"

#include <QBuffer>
#include <QClipboard>
#include <QDeadlineTimer>
#include <QGuiApplication>
#include <QImage>
#include <QMimeData>
#include <QPointer>

#include <utility>
#include <vector>

namespace
{
constexpr QLatin1String plainText("text/plain;charset=utf-8");
// The document itself first: pasted into another of ours, or LibreOffice's, nothing of it is lost.
const QStringList copied{
    QStringLiteral("application/x-openoffice-embed-source-xml;windows_formatname=\"Star Embed Source (XML)\""),
    QStringLiteral("application/x-openoffice-objectdescriptor-xml;windows_formatname=\"Star Object Descriptor (XML)\";typename=\"\";viewaspect=\"1\";width=\"0\";height=\"0\";posx=\"0\";posy=\"0\""),
    QStringLiteral("text/rtf"),
    QStringLiteral("text/html"),
    QStringLiteral("image/svg+xml"),
    QStringLiteral("image/png"),
    plainText,
};
// What is pasted right after it was copied waits for LibreOffice to have given it, unless that takes too long.
QDeadlineTimer copying(0);
std::vector<std::function<void()>> afterCopying;
}

void ClipboardBridge::copy(OfficeDocument *document)
{
    QCborArray types;
    for (const QString &type : copied) types.append(type);
    copying.setRemainingTime(3000);
    document->ask({Protocol::Copy, types}, [](const QCborValue &answer) {
        auto *data = new QMimeData;
        for (const QCborValue &item : answer.toArray()) {
            const QString type = item.toArray().at(0).toString();
            const QByteArray bytes = item.toArray().at(1).toByteArray();
            if (type.startsWith(QLatin1String("text/plain"))) data->setText(QString::fromUtf8(bytes));
            else data->setData(type, bytes);
        }
        // Nothing selected leaves what was copied before.
        if (data->formats().isEmpty()) delete data;
        else QGuiApplication::clipboard()->setMimeData(data);
        copying.setRemainingTime(0);
        for (const auto &paste : std::exchange(afterCopying, {})) paste();
    });
}

void ClipboardBridge::selectedText(OfficeDocument *document, std::function<void(const QString &)> done)
{
    document->ask({Protocol::SelectedText, plainText}, [done](const QCborValue &answer) { done(answer.toString()); });
}

void ClipboardBridge::paste(OfficeDocument *document, bool asText)
{
    if (!copying.hasExpired()) return afterCopying.push_back([document = QPointer(document), asText] { if (document) paste(document, asText); });
    insert(document, QGuiApplication::clipboard()->mimeData(), asText);
}

bool ClipboardBridge::insert(OfficeDocument *document, const QMimeData *data, bool asText)
{
    if (!data) return false;
    QCborArray items;
    const auto add = [&items](const QString &type, const QByteArray &bytes) { if (!bytes.isEmpty()) items.append(QCborArray{type, bytes}); };
    if (!asText) {
        for (const QString &type : data->formats()) {
            if (type.startsWith(QLatin1String("application/x-openoffice")) || type.startsWith(QLatin1String("application/x-libreoffice"))
                || type == QLatin1String("text/html") || type == QLatin1String("text/rtf") || type == QLatin1String("application/rtf")
                || type == QLatin1String("image/svg+xml") || type == QLatin1String("image/png"))
                add(type, data->data(type));
        }
        // A picture in a format of Qt's own.
        if (data->hasImage() && !data->hasFormat(QStringLiteral("image/png"))) {
            QByteArray png;
            QBuffer buffer(&png);
            buffer.open(QIODevice::WriteOnly);
            qvariant_cast<QImage>(data->imageData()).save(&buffer, "PNG");
            add(QStringLiteral("image/png"), png);
        }
    }
    if (data->hasText()) add(plainText, data->text().toUtf8());
    if (items.isEmpty()) return false;
    document->send({Protocol::SetClipboard, items});
    // Not run(), whose Paste comes back here.
    document->send({Protocol::Uno, asText ? QStringLiteral(".uno:PasteUnformatted") : QStringLiteral(".uno:Paste"), QString(), false});
    return true;
}
