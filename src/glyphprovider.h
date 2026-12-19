#pragma once

#include <QCache>
#include <QImage>
#include <QMutex>
#include <QQuickImageProvider>

// Renders Folio's vector line icons, spinner arc, and grid folder card once
// per (name, size, dpr, color, style) with QPainter and shares the tiny
// resulting QImage across every row, tile, sidebar item and toolbar button.
// This eliminates QtQuick.Shapes (libQt6QuickShapes + per-instance curve
// tessellation and Shape/ShapePath/PathSvg QML subtrees).
class GlyphProvider : public QQuickImageProvider {
public:
    GlyphProvider();
    QImage requestImage(const QString &id, QSize *size, const QSize &requestedSize) override;

private:
    QImage render(const QString &id) const;

    mutable QMutex m_mutex;
    mutable QCache<QString, QImage> m_cache{1024 * 1024}; // 1 MB max
};
