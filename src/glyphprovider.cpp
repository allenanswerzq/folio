#include "glyphprovider.h"

#include <QColor>
#include <QPainter>
#include <QPainterPath>
#include <QPen>
#include <QTransform>
#include <QtMath>
#include <algorithm>
#include <cmath>

namespace {

void addCircle(QPainterPath &p, qreal cx, qreal cy, qreal r) {
    p.addEllipse(QPointF(cx, cy), r, r);
}

void addBox(QPainterPath &p, qreal x, qreal y, qreal w, qreal h, qreal rad) {
    if (rad <= 0.0) {
        p.addRect(QRectF(x, y, w, h));
        return;
    }
    const qreal x2 = x + w, y2 = y + h;
    p.moveTo(x + rad, y);
    p.lineTo(x2 - rad, y);
    p.quadTo(x2, y, x2, y + rad);
    p.lineTo(x2, y2 - rad);
    p.quadTo(x2, y2, x2 - rad, y2);
    p.lineTo(x + rad, y2);
    p.quadTo(x, y2, x, y2 - rad);
    p.lineTo(x, y + rad);
    p.quadTo(x, y, x + rad, y);
    p.closeSubpath();
}

void addPage(QPainterPath &p, qreal r) {
    if (r <= 0.0) {
        p.moveTo(6, 3);
        p.lineTo(14, 3);
        p.lineTo(18, 7);
        p.lineTo(18, 21);
        p.lineTo(6, 21);
        p.closeSubpath();
    } else {
        p.moveTo(8, 3);
        p.lineTo(14, 3);
        p.lineTo(18, 7);
        p.lineTo(18, 19);
        p.quadTo(18, 21, 16, 21);
        p.lineTo(8, 21);
        p.quadTo(6, 21, 6, 19);
        p.lineTo(6, 5);
        p.quadTo(6, 3, 8, 3);
        p.closeSubpath();
    }
    p.moveTo(14, 3);
    p.lineTo(14, 7);
    p.lineTo(18, 7);
}

void addFolderBox(QPainterPath &p, qreal r) {
    if (r <= 0.0) {
        p.moveTo(3, 6);
        p.lineTo(10, 6);
        p.lineTo(12, 8);
        p.lineTo(21, 8);
        p.lineTo(21, 19);
        p.lineTo(3, 19);
        p.closeSubpath();
    } else {
        p.moveTo(3, 8);
        p.quadTo(3, 6, 5, 6);
        p.lineTo(10, 6);
        p.lineTo(12, 8);
        p.lineTo(19, 8);
        p.quadTo(21, 8, 21, 10);
        p.lineTo(21, 17);
        p.quadTo(21, 19, 19, 19);
        p.lineTo(5, 19);
        p.quadTo(3, 19, 3, 17);
        p.closeSubpath();
    }
}

void addLine(QPainterPath &p, qreal x1, qreal y1, qreal x2, qreal y2) {
    p.moveTo(x1, y1);
    p.lineTo(x2, y2);
}

void addSortDownArrow(QPainterPath &p) {
    addLine(p, 6, 4, 6, 20);
    p.moveTo(3, 17);
    p.lineTo(6, 20);
    p.lineTo(9, 17);
}

QPainterPath buildGlyphPath(const QString &name, bool rounded) {
    QPainterPath p;
    const qreal r = rounded ? 2.0 : 0.0;

    if (name == QLatin1String("documents")) {
        addPage(p, r);
        addLine(p, 9, 12, 15, 12);
        addLine(p, 9, 16, 15, 16);
    } else if (name == QLatin1String("downloads")) {
        addLine(p, 12, 4, 12, 15);
        p.moveTo(7, 10);
        p.lineTo(12, 15);
        p.lineTo(17, 10);
        addLine(p, 4, 20, 20, 20);
    } else if (name == QLatin1String("pictures")) {
        addBox(p, 3, 5, 18, 14, r);
        p.moveTo(3, 16);
        p.lineTo(8, 11);
        p.lineTo(12, 15);
        p.lineTo(15, 12);
        p.lineTo(21, 18);
        addCircle(p, 16, 9, 1.5);
    } else if (name == QLatin1String("music")) {
        p.moveTo(9, 17);
        p.lineTo(9, 5);
        p.lineTo(20, 3);
        p.lineTo(20, 15);
        addCircle(p, 6.5, 17, 2.5);
        addCircle(p, 17.5, 15, 2.5);
    } else if (name == QLatin1String("videos")) {
        addBox(p, 3, 5, 18, 14, r);
        p.moveTo(10, 9);
        p.lineTo(10, 15);
        p.lineTo(15, 12);
        p.closeSubpath();
    } else if (name == QLatin1String("recent")) {
        addCircle(p, 12, 12, 9);
        p.moveTo(12, 7);
        p.lineTo(12, 12);
        p.lineTo(15, 14);
    } else if (name == QLatin1String("trash")) {
        addLine(p, 4, 7, 20, 7);
        p.moveTo(9, 7);
        p.lineTo(9, 4);
        p.lineTo(15, 4);
        p.lineTo(15, 7);
        p.moveTo(6, 7);
        p.lineTo(7, 20);
        p.lineTo(17, 20);
        p.lineTo(18, 7);
    } else if (name == QLatin1String("drive")) {
        addBox(p, 3, 6, 18, 12, r);
        addLine(p, 7, 14, 9, 14);
    } else if (name == QLatin1String("eject")) {
        p.moveTo(12, 5);
        p.lineTo(19, 13);
        p.lineTo(5, 13);
        p.closeSubpath();
        addLine(p, 5, 18, 19, 18);
    } else if (name == QLatin1String("peer")) {
        addBox(p, 4, 4, 16, 11, r);
        addLine(p, 9, 20, 15, 20);
        addLine(p, 12, 15, 12, 20);
    } else if (name == QLatin1String("tailnet")) {
        addCircle(p, 12, 5, 2.5);
        addCircle(p, 5, 18, 2.5);
        addCircle(p, 19, 18, 2.5);
        addLine(p, 10.8, 7.2, 6.2, 15.8);
        addLine(p, 13.2, 7.2, 17.8, 15.8);
        addLine(p, 7.5, 18, 16.5, 18);
    } else if (name == QLatin1String("folder")) {
        addFolderBox(p, r);
    } else if (name == QLatin1String("back")) {
        p.moveTo(15, 6);
        p.lineTo(9, 12);
        p.lineTo(15, 18);
    } else if (name == QLatin1String("forward")) {
        p.moveTo(9, 6);
        p.lineTo(15, 12);
        p.lineTo(9, 18);
    } else if (name == QLatin1String("down")) {
        p.moveTo(6, 9);
        p.lineTo(12, 15);
        p.lineTo(18, 9);
    } else if (name == QLatin1String("filter")) {
        p.moveTo(4, 5);
        p.lineTo(20, 5);
        p.lineTo(14, 12);
        p.lineTo(14, 18);
        p.lineTo(10, 20);
        p.lineTo(10, 12);
        p.closeSubpath();
    } else if (name == QLatin1String("grid")) {
        addBox(p, 4, 4, 6, 6, r / 2.0);
        addBox(p, 14, 4, 6, 6, r / 2.0);
        addBox(p, 4, 14, 6, 6, r / 2.0);
        addBox(p, 14, 14, 6, 6, r / 2.0);
    } else if (name == QLatin1String("list")) {
        addLine(p, 4, 6, 20, 6);
        addLine(p, 4, 12, 20, 12);
        addLine(p, 4, 18, 20, 18);
    } else if (name == QLatin1String("columns")) {
        addBox(p, 3, 4, 18, 16, r);
        addLine(p, 9, 4, 9, 20);
        addLine(p, 15, 4, 15, 20);
    } else if (name == QLatin1String("sort-name")) {
        addSortDownArrow(p);
        p.moveTo(12, 11);
        p.lineTo(15, 4);
        p.lineTo(18, 11);
        addLine(p, 13.2, 8.4, 16.8, 8.4);
        p.moveTo(12, 14);
        p.lineTo(18, 14);
        p.lineTo(12, 20);
        p.lineTo(18, 20);
    } else if (name == QLatin1String("sort-kind")) {
        addSortDownArrow(p);
        addCircle(p, 16.5, 7.5, 3);
        addBox(p, 13.5, 14, 6, 6, r / 2.0);
    } else if (name == QLatin1String("sort-newest")) {
        addSortDownArrow(p);
        addCircle(p, 16.5, 12, 5);
        p.moveTo(16.5, 9);
        p.lineTo(16.5, 12.2);
        p.lineTo(18.7, 13.6);
    } else if (name == QLatin1String("sort-oldest")) {
        addLine(p, 6, 20, 6, 4);
        p.moveTo(3, 7);
        p.lineTo(6, 4);
        p.lineTo(9, 7);
        addCircle(p, 16.5, 12, 5);
        p.moveTo(16.5, 9);
        p.lineTo(16.5, 12.2);
        p.lineTo(18.7, 13.6);
    } else if (name == QLatin1String("sort-size")) {
        addSortDownArrow(p);
        addLine(p, 12, 6, 21, 6);
        addLine(p, 12, 12, 18.5, 12);
        addLine(p, 12, 18, 16, 18);
    } else if (name == QLatin1String("play")) {
        p.moveTo(8, 5);
        p.lineTo(8, 19);
        p.lineTo(19, 12);
        p.closeSubpath();
    } else if (name == QLatin1String("pause")) {
        addLine(p, 8, 5, 8, 19);
        addLine(p, 16, 5, 16, 19);
    } else if (name == QLatin1String("open")) {
        p.moveTo(14, 4);
        p.lineTo(20, 4);
        p.lineTo(20, 10);
        addLine(p, 20, 4, 11, 13);
        p.moveTo(18, 14);
        p.lineTo(18, 20);
        p.lineTo(4, 20);
        p.lineTo(4, 6);
        p.lineTo(10, 6);
    } else if (name == QLatin1String("audio")) {
        addLine(p, 4, 10, 4, 14);
        addLine(p, 8, 7, 8, 17);
        addLine(p, 12, 4, 12, 20);
        addLine(p, 16, 8, 16, 16);
        addLine(p, 20, 11, 20, 13);
    } else if (name == QLatin1String("check")) {
        p.moveTo(5, 12);
        p.lineTo(10, 17);
        p.lineTo(19, 7);
    } else if (name == QLatin1String("close")) {
        addLine(p, 6, 6, 18, 18);
        addLine(p, 18, 6, 6, 18);
    } else if (name == QLatin1String("plus")) {
        addLine(p, 12, 5, 12, 19);
        addLine(p, 5, 12, 19, 12);
    } else {
        addPage(p, r);
    }
    return p;
}

QPainterPath buildFolderCardPath(qreal r) {
    QPainterPath p;
    if (r <= 0.0) {
        p.moveTo(4.5, 88.5);
        p.lineTo(4.5, 0.5);
        p.lineTo(46.0, 0.5);
        p.lineTo(50.0, 6.5);
        p.lineTo(123.5, 6.5);
        p.lineTo(123.5, 88.5);
        p.closeSubpath();
        return p;
    }
    const qreal t = std::min(r, 3.0);
    p.moveTo(4.5, 88.5 - r);
    p.lineTo(4.5, 0.5 + r);
    p.quadTo(4.5, 0.5, 4.5 + r, 0.5);
    p.lineTo(46.0 - t, 0.5);
    p.quadTo(46.0, 0.5, 46.0 + t * 0.6, 0.5 + t * 0.9);
    p.lineTo(50.0 - t * 0.6, 6.5 - t * 0.9);
    p.quadTo(50.0, 6.5, 50.0 + t, 6.5);
    p.lineTo(123.5 - r, 6.5);
    p.quadTo(123.5, 6.5, 123.5, 6.5 + r);
    p.lineTo(123.5, 88.5 - r);
    p.quadTo(123.5, 88.5, 123.5 - r, 88.5);
    p.lineTo(4.5 + r, 88.5);
    p.quadTo(4.5, 88.5, 4.5, 88.5 - r);
    p.closeSubpath();
    return p;
}

QColor parseColor(const QString &hex) {
    if (hex == QLatin1String("transparent"))
        return Qt::transparent;
    return QColor::fromString(hex.startsWith('#') ? hex : QStringLiteral("#") + hex);
}

} // namespace

GlyphProvider::GlyphProvider() : QQuickImageProvider(QQuickImageProvider::Image) {}

QImage GlyphProvider::requestImage(const QString &id, QSize *size, const QSize &) {
    {
        QMutexLocker lock(&m_mutex);
        if (const QImage *cached = m_cache.object(id)) {
            if (size)
                *size = cached->size();
            return *cached;
        }
    }

    QImage img = render(id);
    if (size)
        *size = img.size();
    if (!img.isNull()) {
        const int cost = std::max(1, static_cast<int>(img.sizeInBytes()));
        QMutexLocker lock(&m_mutex);
        m_cache.insert(id, new QImage(img), cost);
    }
    return img;
}

QImage GlyphProvider::render(const QString &id) const {
    const QStringList parts = id.split('/');
    if (parts.isEmpty())
        return {};

    // folder-card/<dpr>/<radius>/<strokeWidth>/<fillColor>/<strokeColor>
    if (parts.at(0) == QLatin1String("folder-card") && parts.size() >= 6) {
        const qreal dpr = qBound(1.0, parts.at(1).toDouble(), 4.0);
        const qreal radius = qBound(0.0, parts.at(2).toDouble(), 20.0);
        const qreal strokeWidth = qBound(0.0, parts.at(3).toDouble(), 8.0);
        const QColor fill = parseColor(parts.at(4));
        const QColor stroke = parseColor(parts.at(5));

        const int pw = std::max(1, qCeil(128.0 * dpr));
        const int ph = std::max(1, qCeil(92.0 * dpr));
        QImage img(pw, ph, QImage::Format_ARGB32_Premultiplied);
        img.fill(Qt::transparent);
        img.setDevicePixelRatio(dpr);
        QPainter painter(&img);
        painter.setRenderHint(QPainter::Antialiasing, true);
        const QPainterPath path = buildFolderCardPath(radius);
        painter.setBrush(fill);
        if (stroke.alpha() > 0 && strokeWidth > 0.0) {
            QPen pen(stroke, strokeWidth, Qt::SolidLine, Qt::SquareCap,
                     radius > 0.0 ? Qt::RoundJoin : Qt::MiterJoin);
            painter.setPen(pen);
        } else {
            painter.setPen(Qt::NoPen);
        }
        painter.drawPath(path);
        return img;
    }

    // spinner/<logicalSize>/<dpr>/<color>
    if (parts.at(0) == QLatin1String("spinner") && parts.size() >= 4) {
        const qreal logical = qBound(4.0, parts.at(1).toDouble(), 256.0);
        const qreal dpr = qBound(1.0, parts.at(2).toDouble(), 4.0);
        const QColor color = parseColor(parts.at(3));

        const int px = std::max(1, qCeil(logical * dpr));
        QImage img(px, px, QImage::Format_ARGB32_Premultiplied);
        img.fill(Qt::transparent);
        img.setDevicePixelRatio(dpr);
        QPainter painter(&img);
        painter.setRenderHint(QPainter::Antialiasing, true);
        QPen pen(color, 1.6, Qt::SolidLine, Qt::RoundCap, Qt::RoundJoin);
        painter.setPen(pen);
        painter.setBrush(Qt::NoBrush);
        const qreal r = std::max(1.0, logical / 2.0 - 1.0);
        const QRectF box(logical / 2.0 - r, logical / 2.0 - r, r * 2.0, r * 2.0);
        // QPainter angles are counter-clockwise in 1/16th degrees; QtQuick PathAngleArc
        // starts at 0 (3 o'clock) sweeping 270 degrees clockwise.
        painter.drawArc(box, 0, -270 * 16);
        return img;
    }

    // <name>/<logicalSize>/<dpr>/<stroke>/<rounded>/<color>
    if (parts.size() >= 6) {
        const QString &name = parts.at(0);
        const qreal logical = qBound(4.0, parts.at(1).toDouble(), 512.0);
        const qreal dpr = qBound(1.0, parts.at(2).toDouble(), 4.0);
        const qreal stroke = qBound(0.5, parts.at(3).toDouble(), 8.0);
        const bool rounded = parts.at(4) == QLatin1String("1");
        const QColor color = parseColor(parts.at(5));

        const int px = std::max(1, qCeil(logical * dpr));
        QImage img(px, px, QImage::Format_ARGB32_Premultiplied);
        img.fill(Qt::transparent);
        img.setDevicePixelRatio(dpr);
        QPainter painter(&img);
        painter.setRenderHint(QPainter::Antialiasing, true);

        QTransform scale;
        scale.scale(logical / 24.0, logical / 24.0);
        const QPainterPath path = scale.map(buildGlyphPath(name, rounded));

        QPen pen(color, stroke, Qt::SolidLine,
                 rounded ? Qt::RoundCap : Qt::SquareCap,
                 rounded ? Qt::RoundJoin : Qt::MiterJoin);
        painter.setPen(pen);
        painter.setBrush(Qt::NoBrush);
        painter.drawPath(path);
        return img;
    }

    return {};
}
