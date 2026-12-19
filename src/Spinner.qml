import QtQuick
import QtQuick.Window
import "Format.js" as Format

// A small turning arc, for work under way with no end in sight yet (a
// search going through the folders below).
Item {
    id: spinner
    property real size: 14
    property color color: theme.secondaryForeground
    readonly property real effectiveSize: Math.round(size * theme.textScale)
    readonly property real dpr: Math.max(1, Screen.devicePixelRatio || 1)
    implicitWidth: effectiveSize
    implicitHeight: effectiveSize

    Image {
        anchors.fill: parent
        smooth: true
        source: spinner.visible && spinner.effectiveSize > 0
              ? "image://glyph/spinner/" + spinner.effectiveSize + "/" + spinner.dpr.toFixed(2) + "/" + Format.colorHex(spinner.color)
              : ""
        RotationAnimator on rotation {
            running: spinner.visible
            from: 0
            to: 360
            duration: 900
            loops: Animation.Infinite
        }
    }
}
