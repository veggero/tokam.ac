// SPDX-FileCopyrightText: 2026 Niccolò Venerandi <niccolo@venerandi.com>
// SPDX-License-Identifier: GPL-2.0-or-later

#pragma once

#include <QSGFlatColorMaterial>
#include <QSGGeometryNode>
#include <QString>
#include <QStringList>

// Nodes of plain rectangles, and LibreOffice's way of writing one.
namespace Marks
{
inline QRect rectangle(const QString &text)
{
    const QStringList n = text.split(QLatin1Char(','));
    return n.size() < 4 ? QRect() : QRect(n[0].trimmed().toInt(), n[1].trimmed().toInt(), n[2].trimmed().toInt(), n[3].trimmed().toInt());
}

inline QSGGeometryNode *rectangles(const QList<QRectF> &list, const QColor &color)
{
    auto *geometry = new QSGGeometry(QSGGeometry::defaultAttributes_Point2D(), int(list.size()) * 6);
    geometry->setDrawingMode(QSGGeometry::DrawTriangles);
    QSGGeometry::Point2D *v = geometry->vertexDataAsPoint2D();
    for (const QRectF &r : list) {
        const float left = float(r.left()), top = float(r.top()), right = float(r.right()), bottom = float(r.bottom());
        (v++)->set(left, top); (v++)->set(right, top); (v++)->set(left, bottom);
        (v++)->set(right, top); (v++)->set(right, bottom); (v++)->set(left, bottom);
    }
    auto *node = new QSGGeometryNode;
    node->setGeometry(geometry);
    auto *material = new QSGFlatColorMaterial;
    material->setColor(color);
    node->setMaterial(material);
    node->setFlags(QSGNode::OwnsGeometry | QSGNode::OwnsMaterial | QSGNode::OwnedByParent);
    return node;
}

inline QSGClipNode *clipped(const QRectF &area)
{
    auto *node = new QSGClipNode;
    node->setIsRectangular(true);
    node->setClipRect(area);
    auto *geometry = new QSGGeometry(QSGGeometry::defaultAttributes_Point2D(), 4);
    QSGGeometry::updateRectGeometry(geometry, area);
    node->setGeometry(geometry);
    node->setFlags(QSGNode::OwnsGeometry | QSGNode::OwnedByParent);
    return node;
}

// The four sides of a frame.
inline void frame(QList<QRectF> &list, const QRectF &r, qreal width)
{
    list << QRectF(r.left(), r.top(), r.width(), width) << QRectF(r.left(), r.bottom() - width, r.width(), width)
         << QRectF(r.left(), r.top() + width, width, r.height() - 2 * width) << QRectF(r.right() - width, r.top() + width, width, r.height() - 2 * width);
}
}
