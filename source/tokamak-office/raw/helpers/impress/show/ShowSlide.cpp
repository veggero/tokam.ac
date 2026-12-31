// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#include "ShowSlide.h"
#include "Letters.h"

#include <QCborArray>
#include <QJsonArray>
#include <QJsonDocument>

using namespace Qt::StringLiterals;

static QRectF rectOf(const QJsonValue &from, const QSizeF &size)
{
    return {from[0].toDouble() / size.width(), from[1].toDouble() / size.height(), from[2].toDouble() / size.width(), from[3].toDouble() / size.height()};
}

namespace
{
// A layer as LibreOffice drew it.
struct Drawn {
    explicit Drawn(const QCborValue &entry)
    {
        const QCborArray parts = entry.toArray();
        said = QJsonDocument::fromJson(parts.at(1).toString().toUtf8()).object();
        const QByteArray bytes = parts.at(2).toByteArray();
        const QRect seen(int(parts.at(3).toInteger()), int(parts.at(4).toInteger()), int(parts.at(5).toInteger()), int(parts.at(6).toInteger()));
        if (seen.isEmpty() || bytes.size() < qsizetype(seen.width()) * seen.height() * 4) return;
        place = seen;
        picture = QImage(reinterpret_cast<const uchar *>(bytes.constData()), seen.width(), seen.height(), QImage::Format_ARGB32_Premultiplied).convertToFormat(QImage::Format_RGBA8888_Premultiplied);
    }
    // With nothing around it, up to `whole`.
    QImage within(const QRect &whole) const { return picture.copy(whole.translated(-place.topLeft())); }

    QJsonObject said;
    QRect place;
    QImage picture;
};

// What is moved by words (1) or by letters (2).
void findIterated(const QJsonObject &node, QHash<QString, int> &found)
{
    if (const int by = node["iterateType"_L1].toInt()) found[node["target"_L1].toString()] = qMax(by, found.value(node["target"_L1].toString()));
    const QJsonArray children = node["children"_L1].toArray();
    for (const auto &child : children) findIterated(child.toObject(), found);
}
}

ShowSlidePtr ShowSlide::read(const QCborValue &drawn, const QCborValue &dressed, const QJsonObject &told, const QSizeF &size)
{
    const auto slide = std::make_shared<ShowSlide>();
    const QCborArray answer = drawn.toArray(), layers = answer.at(2).toArray(), others = dressed.toArray().at(2).toArray();
    slide->index = told["index"_L1].toInt();
    slide->hash = told["hash"_L1].toString();
    slide->picture = QSize(int(answer.at(0).toInteger()), int(answer.at(1).toInteger()));
    const double wide = qMax(1, slide->picture.width()), high = qMax(1, slide->picture.height());
    const QSizeF twips = size * 1440.0 / 2540.0;
    const auto partOf = [&](const QRect &place) { return QRectF(place.x() / wide, place.y() / high, place.width() / wide, place.height() / high); };
    const auto nameOf = [&told](const QJsonObject &content) {
        const QString name = content["hash"_L1].toString();
        const qsizetype end = name.indexOf(u'_');
        return end > 0 ? told["layers"_L1][name.left(end)].toString() + name.mid(end) : name;
    };
    QHash<QString, Drawn> wearing;
    for (const QCborValue &entry : others) {
        const Drawn other(entry);
        if (other.said["type"_L1].toString() == "animated"_L1 && !other.picture.isNull()) wearing.insert(nameOf(other.said["content"_L1].toObject()), other);
    }
    QHash<QString, int> iterated;
    findIterated(told["animation"_L1].toObject(), iterated);

    // The page number and such are drawn before the master page, which says where they go among its own.
    QHash<QString, Layer> fields;
    QHash<QString, Timeline::Layer> named;
    QHash<QString, QStringList> pieces;
    for (const QCborValue &entry : layers) {
        const Drawn from(entry);
        const QJsonObject content = from.said["content"_L1].toObject();
        const QString group = from.said["group"_L1].toString();
        Layer layer;
        layer.rect = layer.bounds = partOf(from.place);
        layer.picture = from.picture;
        if (group == "Background"_L1) {
            if (!layer.picture.isNull()) slide->layers.append(layer);
            continue;
        }
        if (group == "TextFields"_L1) {
            fields.insert(content["hash"_L1].toString(), layer);
            continue;
        }
        if (from.said["type"_L1].toString() == "placeholder"_L1) layer = fields.value(content["hash"_L1].toString());
        else if (from.said["type"_L1].toString() == "animated"_L1) {
            layer.name = nameOf(content);
            const bool paragraph = layer.name.contains(u'_');
            const QJsonObject at = content["bounds"_L1].toObject();
            // LibreOffice says the whole shape's of a paragraph.
            if (!paragraph && at["width"_L1].toDouble() > 0)
                layer.bounds = QRectF(at["x"_L1].toDouble() / twips.width(), at["y"_L1].toDouble() / twips.height(), at["width"_L1].toDouble() / twips.width(), at["height"_L1].toDouble() / twips.height());
            const auto color = [&content](QLatin1StringView name) { return QColor(content[name].toString()); };
            const QJsonValue ink = told["inks"_L1][layer.name];
            layer.colors = {layer.bounds, color("fillColor"_L1), color("lineColor"_L1), ink.isDouble() ? QColor::fromRgb(QRgb(ink.toInteger())) : color("fontColor"_L1)};
            named.insert(layer.name, layer.colors);
            if (const auto other = wearing.constFind(layer.name); other != wearing.constEnd()) {
                const QRect both = from.place | other->place;
                layer.picture = from.within(both);
                layer.dressed = other->within(both);
                layer.rect = partOf(both);
            }
            // Its words or letters, if some effect goes from one to the next: not of a shape that has more than its text.
            const int by = iterated.value(layer.name, iterated.value(layer.name.section(u'_', 0, 0)));
            if (by && !layer.picture.isNull() && (paragraph || !(layer.colors.fill.isValid() || layer.colors.line.isValid()))) {
                const QPoint corner(qRound(layer.rect.x() * wide), qRound(layer.rect.y() * high));
                const QList<QRect> found = lettersOf(layer.picture, told["texts"_L1][layer.name].toString(), by == 1);
                for (const QRect &place : found) {
                    Layer piece = layer;
                    piece.name = layer.name + u'.' + QString::number(pieces[layer.name].size());
                    piece.rect = piece.bounds = piece.colors.bounds = partOf(place.translated(corner));
                    piece.picture = layer.picture.copy(place);
                    if (!layer.dressed.isNull()) piece.dressed = layer.dressed.copy(place);
                    pieces[layer.name].append(piece.name);
                    named.insert(piece.name, piece.colors);
                    slide->layers.append(piece);
                }
                if (!found.isEmpty()) continue;
            }
        }
        if (!layer.picture.isNull()) slide->layers.append(layer);
    }
    slide->timeline = Timeline(told["animation"_L1].toObject(), named, pieces);

    const auto links = told["links"_L1].toArray(), media = told["media"_L1].toArray(), notes = told["notes"_L1].toArray();
    for (const auto &link : links) slide->links.append({rectOf(link["rect"_L1], size), link["shape"_L1].toString(), link["does"_L1].toString(), link["where"_L1].toVariant()});
    QSet<QString> commanded;
    for (const auto &step : slide->timeline.steps()) for (const auto &cue : step.cues) if (cue.command) commanded.insert(cue.target);
    for (const auto &trigger : slide->timeline.triggers()) for (const auto &step : trigger.steps) for (const auto &cue : step.cues) if (cue.command) commanded.insert(cue.target);
    for (const auto &one : media) {
        QVariantMap made = one.toObject().toVariantMap();
        made["rect"_L1] = rectOf(one["rect"_L1], size);
        made["commanded"_L1] = commanded.contains(made["shape"_L1].toString());
        slide->media.append(made);
    }
    const QJsonObject triggers = told["triggers"_L1].toObject();
    for (auto trigger = triggers.begin(); trigger != triggers.end(); ++trigger) slide->triggers.insert(trigger.key(), rectOf(*trigger, size));
    for (const auto &line : notes) slide->notes.append(line.toString());
    return slide;
}
