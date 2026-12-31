// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#include "DocumentPictures.h"
#include "Protocol.h"

#include <KZip>
#include <QCryptographicHash>
#include <QDateTime>
#include <QDir>
#include <QFileInfo>
#include <QImage>
#include <QQuickTextureFactory>
#include <QStandardPaths>
#include <QThreadPool>

static QString kept(const QUrl &file)
{
    const QString folder = QStandardPaths::writableLocation(QStandardPaths::CacheLocation) + QStringLiteral("/pictures/");
    return folder + QString::fromLatin1(QCryptographicHash::hash(file.toEncoded(), QCryptographicHash::Sha1).toHex()) + QStringLiteral(".png");
}

QImage DocumentPictures::inside(const QString &path)
{
    KZip zip(path);
    if (!zip.open(QIODevice::ReadOnly)) return {};
    for (const char *name : {"Thumbnails/thumbnail.png", "docProps/thumbnail.jpeg"})
        if (const KArchiveFile *picture = zip.directory()->file(QLatin1String(name))) return QImage::fromData(picture->data());
    return {};
}

namespace
{
class Response : public QQuickImageResponse
{
public:
    explicit Response(const QUrl &file)
    {
        QThreadPool::globalInstance()->start([this, file] {
            const QFileInfo picture(kept(file)), document(file.toLocalFile());
            // Older than the file, somebody else has written that since.
            if (picture.exists() && (!file.isLocalFile() || picture.lastModified() >= document.lastModified())) m_image = QImage(picture.filePath());
            if (m_image.isNull() && file.isLocalFile()) m_image = DocumentPictures::inside(file.toLocalFile());
            Q_EMIT finished();
        });
    }
    QQuickTextureFactory *textureFactory() const override { return QQuickTextureFactory::textureFactoryForImage(m_image); }
    QString errorString() const override { return m_image.isNull() ? QStringLiteral("no picture") : QString(); }

private:
    QImage m_image;
};
}

QQuickImageResponse *DocumentPictures::requestImageResponse(const QString &id, const QSize &)
{
    return new Response(QUrl(QUrl::fromPercentEncoding(id.section(QLatin1Char('?'), 0, 0).toLatin1())));
}

void DocumentPictures::draw(OfficeDocument *document, const QSize &size, std::function<void(const QImage &)> done)
{
    document->ask({Protocol::Thumbnail, size.width(), size.height()}, [done = std::move(done)](const QCborValue &answer) {
        const QCborArray parts = answer.toArray();
        const QByteArray bytes = parts.at(2).toByteArray();
        const int width = int(parts.at(0).toInteger()), height = int(parts.at(1).toInteger());
        if (width <= 0 || bytes.size() < qsizetype(width) * height * 4) return done({});
        done(QImage(reinterpret_cast<const uchar *>(bytes.constData()), width, height, width * 4, QImage::Format_ARGB32_Premultiplied).copy());
    });
}

void DocumentPictures::take(OfficeDocument *document, const QUrl &file)
{
    // One with a password is not to be read by who does not know it, its first page included.
    if (document->encrypted()) return forget(file);
    draw(document, QSize(480, 640), [file](const QImage &picture) {
        const QString path = kept(file);
        QDir().mkpath(QFileInfo(path).path());
        if (!picture.isNull()) picture.save(path);
    });
}

void DocumentPictures::forget(const QUrl &file)
{
    QFile::remove(kept(file));
}

QUrl DocumentPicture::of(const QUrl &file)
{
    if (file.isEmpty()) return {};
    const qint64 stamp = std::max(QFileInfo(file.toLocalFile()).lastModified().toMSecsSinceEpoch(), QFileInfo(kept(file)).lastModified().toMSecsSinceEpoch());
    return QUrl(QStringLiteral("image://documents/") + QString::fromLatin1(QUrl::toPercentEncoding(file.toString(QUrl::FullyEncoded))) + QLatin1Char('?') + QString::number(stamp));
}
