import QtQuick
import QtQuick.Templates as T

// A thin rule between groups of menu entries, with little room around it.
T.MenuSeparator {
    property bool shown: true
    visible: shown
    height: shown ? implicitHeight : 0
    implicitWidth: Math.max(implicitBackgroundWidth + leftInset + rightInset,
                            implicitContentWidth + leftPadding + rightPadding)
    implicitHeight: Math.max(implicitBackgroundHeight + topInset + bottomInset,
                             implicitContentHeight + topPadding + bottomPadding)
    topPadding: 4
    bottomPadding: 4
    contentItem: Rectangle {
        implicitWidth: 200
        implicitHeight: 1
        color: Qt.alpha(theme.foreground, 0.12)
    }
}
