import QtQuick
import QtQuick.Window
import "Format.js" as Format

// One family of line icons, drawn on a 24-unit grid with the same stroke and
// square ends, so places, toolbar and tiles all match. Rendered in C++ by
// GlyphProvider and cached across all rows/tiles/toolbars so QML never loads
// QtQuick.Shapes. A plugin's own SVG icon is colored via plugin-icon.
Item {
    id: glyph

    property string name: "file"
    property color color: theme.foreground
    property real size: 18
    property real stroke: 1.6
    // UI glyphs follow the desktop text size; icons inside a pre-scaled art
    // box (such as grid tiles) or fixed hero previews opt out to avoid
    // scaling twice.
    property bool scaled: true
    readonly property real effectiveSize: scaled ? Math.round(size * theme.textScale) : size
    readonly property bool picture: name.endsWith(".svg")
    readonly property real dpr: Math.max(1, Screen.devicePixelRatio || 1)

    implicitWidth: effectiveSize
    implicitHeight: effectiveSize

    Image {
        anchors.fill: parent
        smooth: true
        sourceSize: Qt.size(Math.max(1, Math.ceil(glyph.effectiveSize * glyph.dpr)),
                            Math.max(1, Math.ceil(glyph.effectiveSize * glyph.dpr)))
        source: !glyph.visible || glyph.effectiveSize <= 0 ? ""
              : glyph.picture
              ? "image://plugin-icon/" + String(glyph.color).slice(-6) + "/" + encodeURIComponent(glyph.name)
              : "image://glyph/" + glyph.name + "/" + glyph.effectiveSize + "/" + glyph.dpr.toFixed(2)
                + "/" + glyph.stroke + "/" + (theme.radius > 0 ? "1" : "0") + "/" + Format.colorHex(glyph.color)
    }
}
