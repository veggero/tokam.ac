// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#include "SlideCanvas.h"

#include <QQuickWindow>
#include <QSGGeometryNode>
#include <QSGMaterial>
#include <QSGSimpleRectNode>
#include <QSGTexture>
#include <QTransform>

#include <cstring>

namespace
{
// As resources/shaders/layer.glsl has it, after the matrix.
struct Told {
    float look[4] = {-1, 0, 0, 0};
    float whole[4] = {};
    float was[3][4] = {};
    float now[3][4] = {};
    float pixel[2] = {};
    float opacity = 1, progress = 1, aspect = 1, bold = 0;
};

class LayerMaterial : public QSGMaterial
{
public:
    LayerMaterial() { setFlag(Blending | NoBatching); }
    QSGMaterialType *type() const override { static QSGMaterialType type; return &type; }
    QSGMaterialShader *createShader(QSGRendererInterface::RenderMode) const override;

    Told told;
    std::unique_ptr<QSGTexture> picture, other; // the second in the font and with the underline of an effect
    bool dressed = false;
};

class LayerShader : public QSGMaterialShader
{
public:
    LayerShader()
    {
        setShaderFileName(VertexStage, QStringLiteral(":/qt/qml/Office/resources/shaders/layer.vert.qsb"));
        setShaderFileName(FragmentStage, QStringLiteral(":/qt/qml/Office/resources/shaders/layer.frag.qsb"));
    }
    bool updateUniformData(RenderState &state, QSGMaterial *material, QSGMaterial *) override
    {
        Told told = static_cast<LayerMaterial *>(material)->told;
        told.opacity *= state.opacity();
        char *data = state.uniformData()->data();
        const QMatrix4x4 matrix = state.combinedMatrix();
        std::memcpy(data, matrix.constData(), 64);
        std::memcpy(data + 64, &told, sizeof(told));
        return true;
    }
    void updateSampledImage(RenderState &state, int, QSGTexture **texture, QSGMaterial *material, QSGMaterial *) override
    {
        const auto of = static_cast<LayerMaterial *>(material);
        *texture = (of->dressed && of->other ? of->other : of->picture).get();
        (*texture)->commitTextureOperations(state.rhi(), state.resourceUpdateBatch());
    }
};

QSGMaterialShader *LayerMaterial::createShader(QSGRendererInterface::RenderMode) const { return new LayerShader; }

struct Corner {
    float x, y, inPictureX, inPictureY, inShapeX, inShapeY;
};
const QSGGeometry::AttributeSet &corners()
{
    static const QSGGeometry::Attribute attributes[] = {
        QSGGeometry::Attribute::create(0, 2, QSGGeometry::FloatType, true),
        QSGGeometry::Attribute::create(1, 2, QSGGeometry::FloatType),
        QSGGeometry::Attribute::create(2, 2, QSGGeometry::FloatType),
    };
    static const QSGGeometry::AttributeSet set{3, sizeof(Corner), attributes};
    return set;
}

class LayerNode : public QSGGeometryNode
{
public:
    explicit LayerNode(const ShowSlide::Layer &shown) : layer(shown), geometry(corners(), 4)
    {
        geometry.setDrawingMode(QSGGeometry::DrawTriangleStrip);
        setGeometry(&geometry);
        setMaterial(&material);
    }

    void show(const LayerState *state, const QSizeF &size)
    {
        const QRectF &bounds = layer.bounds, &rect = layer.rect, over = state && !state->wipedOver.isNull() ? state->wipedOver : bounds;
        QTransform move;
        Told told;
        if (state) {
            const double wide = bounds.width() > 0 ? state->width / bounds.width() : 1, high = bounds.height() > 0 ? state->height / bounds.height() : 1;
            move.translate(state->x * size.width(), state->y * size.height());
            move.rotate(state->rotation);
            QTransform shape = QTransform::fromScale(wide * state->textScale, high * state->textScale);
            shape *= QTransform(1, 0, state->skewX - (state->italic ? 0.2 : 0), 1, 0, 0) * QTransform(1, state->skewY, 0, 1, 0, 0);
            move = QTransform::fromTranslate(-bounds.center().x() * size.width(), -bounds.center().y() * size.height()) * shape * move;

            told.opacity = state->visible ? float(state->opacity) : 0;
            if (state->wipe) {
                const QVector4D &look = state->wipe->look;
                for (int i = 0; i < 4; ++i) told.look[i] = look[i];
                told.progress = float(state->wiped);
                told.aspect = float(over.width() * wide * size.width() / qMax(1.0, over.height() * high * size.height()));
            }
            const auto put = [](float *to, const QColor &color) {
                const QColor rgb = color.toRgb();
                to[0] = rgb.redF(), to[1] = rgb.greenF(), to[2] = rgb.blueF(), to[3] = 1;
            };
            if (state->dim) put(told.whole, *state->dim);
            else if (state->all) put(told.whole, *state->all);
            if (state->fill || state->line || state->text) {
                const std::pair<QColor, std::optional<QColor>> colors[] = {{layer.colors.fill, state->fill}, {layer.colors.line, state->line}, {layer.colors.text, state->text}};
                for (int i = 0; i < 3; ++i) {
                    if (!colors[i].first.isValid()) continue;
                    put(told.was[i], colors[i].first);
                    put(told.now[i], colors[i].second.value_or(colors[i].first));
                }
            }
            told.bold = state->bold ? float(layer.picture.width() / qMax(1e-3, rect.width()) / 1500) : 0;
        }
        told.pixel[0] = 1 / float(layer.picture.width());
        told.pixel[1] = 1 / float(layer.picture.height());

        auto corner = static_cast<Corner *>(geometry.vertexData());
        for (int i = 0; i < 4; ++i, ++corner) {
            const double right = i & 1, down = i >> 1;
            const QPointF at(rect.x() + right * rect.width(), rect.y() + down * rect.height());
            const QPointF there = move.map(QPointF(at.x() * size.width(), at.y() * size.height()));
            *corner = {float(there.x()), float(there.y()), float(right), float(down), over.width() > 0 ? float((at.x() - over.x()) / over.width()) : float(right),
                over.height() > 0 ? float((at.y() - over.y()) / over.height()) : float(down)};
        }
        material.told = told;
        material.dressed = state && state->dressed;
        markDirty(DirtyGeometry | DirtyMaterial);
    }

    ShowSlide::Layer layer;
    LayerMaterial material;

private:
    QSGGeometry geometry;
};

struct SlideNode : QSGNode {
    SlideNode() { paper.setColor(Qt::white); paper.setFlag(OwnedByParent, false); appendChildNode(&paper); }
    QSGSimpleRectNode paper;
    ShowSlidePtr slide;
    QList<LayerNode *> layers;
};
}

SlideCanvas::SlideCanvas(QQuickItem *parent)
    : QQuickItem(parent)
{
    setFlag(ItemHasContents);
}

void SlideCanvas::setPlay(SlidePlay *play)
{
    if (m_play == play) return;
    if (m_play) m_play->disconnect(this);
    m_play = play;
    if (play) connect(play, &SlidePlay::changed, this, &QQuickItem::update);
    update();
    Q_EMIT playChanged();
}

void SlideCanvas::geometryChange(const QRectF &now, const QRectF &before)
{
    QQuickItem::geometryChange(now, before);
    update();
}

QSGNode *SlideCanvas::updatePaintNode(QSGNode *old, UpdatePaintNodeData *)
{
    auto node = static_cast<SlideNode *>(old);
    const ShowSlidePtr slide = m_play ? m_play->slide() : nullptr;
    if (!slide || width() <= 0 || height() <= 0) {
        delete node;
        return nullptr;
    }
    if (!node) node = new SlideNode;
    node->paper.setRect(boundingRect());
    const auto pictureOf = [this](const QImage &image) {
        QSGTexture *made = window()->createTextureFromImage(image, {QQuickWindow::TextureHasAlphaChannel, QQuickWindow::TextureHasMipmaps});
        made->setFiltering(QSGTexture::Linear);
        // Letters stay whole in the small copies, those of the presenter.
        made->setMipmapFiltering(QSGTexture::Linear);
        return made;
    };
    if (node->slide != slide) {
        node->slide = slide;
        qDeleteAll(node->layers);
        node->layers.clear();
        for (const ShowSlide::Layer &layer : slide->layers) {
            const auto made = new LayerNode(layer);
            made->material.picture.reset(pictureOf(layer.picture));
            if (!layer.dressed.isNull()) made->material.other.reset(pictureOf(layer.dressed));
            node->appendChildNode(made);
            node->layers.append(made);
        }
    }
    const auto &states = m_play->states();
    for (LayerNode *layer : std::as_const(node->layers)) {
        const auto state = layer->layer.name.isEmpty() ? states.constEnd() : states.constFind(layer->layer.name);
        layer->show(state == states.constEnd() ? nullptr : &*state, size());
    }
    return node;
}
