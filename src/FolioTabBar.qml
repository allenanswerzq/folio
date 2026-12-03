import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// Compact tmux-style numbered tab strip across the top of the window:
// a left accent badge, numbered tabs (1:name  2:name ...), active tab
// highlighted in bold accent, and a + button on the right.
Rectangle {
    id: tabBar

    property var tabs: []
    property int currentIndex: 0
    signal tabSelected(int index)
    signal tabCloseRequested(int index)
    signal newTabRequested()

    color: Qt.tint(theme.background, Qt.alpha(theme.foreground, theme.light ? 0.025 : 0.035))
    implicitHeight: Math.round(26 * theme.textScale)

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 12
        anchors.rightMargin: 10
        spacing: 6

        // Tmux-style session badge on the left.
        Rectangle {
            Layout.alignment: Qt.AlignVCenter
            implicitWidth: badgeRow.implicitWidth + 10
            implicitHeight: Math.round(18 * theme.textScale)
            radius: Math.min(3, theme.radius)
            color: theme.accent
            Row {
                id: badgeRow
                anchors.centerIn: parent
                spacing: 4
                Glyph {
                    anchors.verticalCenter: parent.verticalCenter
                    name: "folder"
                    size: 11
                    stroke: 1.9
                    color: theme.background
                }
                FolioText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: tabBar.tabs.length
                    color: theme.background
                    size: 10
                    font.weight: Font.Bold
                }
            }
        }

        Flickable {
            id: tabFlick
            Layout.fillWidth: true
            Layout.fillHeight: true
            contentWidth: Math.max(width, tabRow.implicitWidth)
            contentHeight: height
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            function ensureVisible(item) {
                if (!item)
                    return
                if (item.x < contentX)
                    contentX = Math.max(0, item.x - 8)
                else if (item.x + item.width > contentX + width)
                    contentX = Math.min(Math.max(0, contentWidth - width), item.x + item.width - width + 8)
            }

            Row {
                id: tabRow
                height: tabFlick.height
                spacing: 4

                Repeater {
                    id: tabRepeater
                    model: tabBar.tabs
                    Item {
                        id: tab
                        required property var modelData
                        required property int index
                        readonly property bool active: index === tabBar.currentIndex
                        readonly property string label: {
                            translator.language
                            const title = modelData && modelData.paneBackend ? modelData.paneBackend.title : ""
                            return title.length > 0 ? title : qsTr("Files")
                        }
                        readonly property bool showClose: tabBar.tabs.length > 1 && (tabHover.hovered || closeButton.hovered || active)

                        height: tabRow.height
                        width: Math.min(Math.round(190 * theme.textScale), tabContent.implicitWidth + 16)
                        onActiveChanged: if (active) Qt.callLater(() => tabFlick.ensureVisible(tab))

                        Rectangle {
                            anchors.fill: parent
                            anchors.topMargin: 3
                            anchors.bottomMargin: 3
                            radius: Math.min(4, theme.radius)
                            color: tab.active ? Qt.alpha(theme.accent, 0.14)
                                 : tabHover.hovered ? Qt.alpha(theme.foreground, 0.06)
                                 : "transparent"
                        }

                        // Crisp bottom accent rule on the active tab.
                        Rectangle {
                            visible: tab.active
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.leftMargin: 6
                            anchors.rightMargin: 6
                            anchors.bottom: parent.bottom
                            height: 2
                            radius: 1
                            color: theme.accent
                        }

                        HoverHandler { id: tabHover; cursorShape: Qt.PointingHandCursor }
                        TapHandler {
                            acceptedButtons: Qt.LeftButton
                            onTapped: tabBar.tabSelected(tab.index)
                        }
                        TapHandler {
                            acceptedButtons: Qt.MiddleButton
                            enabled: tabBar.tabs.length > 1
                            onTapped: tabBar.tabCloseRequested(tab.index)
                        }

                        RowLayout {
                            id: tabContent
                            anchors.fill: parent
                            anchors.leftMargin: 8
                            anchors.rightMargin: 6
                            spacing: 2

                            FolioText {
                                text: (tab.index + 1) + ":"
                                color: tab.active ? theme.accent : Qt.alpha(theme.secondaryForeground, 0.75)
                                size: 11
                                font.weight: tab.active ? Font.Bold : Font.Medium
                            }
                            FolioText {
                                Layout.fillWidth: true
                                Layout.maximumWidth: Math.round(136 * theme.textScale)
                                Layout.rightMargin: tab.showClose ? 2 : 0
                                text: tab.label
                                textFormat: Text.PlainText
                                elide: Text.ElideMiddle
                                color: tab.active ? theme.accent
                                     : tabHover.hovered ? theme.foreground : theme.secondaryForeground
                                size: 12
                                font.weight: tab.active ? Font.DemiBold : Font.Normal
                            }
                            AbstractButton {
                                id: closeButton
                                visible: tab.showClose
                                implicitWidth: Math.round(16 * theme.textScale)
                                implicitHeight: Math.round(16 * theme.textScale)
                                focusPolicy: Qt.NoFocus
                                hoverEnabled: true
                                text: qsTr("Close tab")
                                Accessible.name: text
                                onClicked: tabBar.tabCloseRequested(tab.index)
                                background: Rectangle {
                                    radius: Math.min(3, theme.radius)
                                    color: closeButton.hovered ? Qt.alpha(theme.foreground, 0.12) : "transparent"
                                }
                                contentItem: Item {
                                    Glyph {
                                        anchors.centerIn: parent
                                        name: "close"
                                        size: 10
                                        stroke: 1.8
                                        color: closeButton.hovered ? theme.foreground : theme.secondaryForeground
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        IconButton {
            implicitWidth: Math.round(22 * theme.textScale)
            implicitHeight: Math.round(22 * theme.textScale)
            glyphSize: 13
            glyph: "plus"
            text: qsTr("New tab")
            onClicked: tabBar.newTabRequested()
        }
    }

    Rectangle {
        anchors.bottom: parent.bottom
        width: parent.width
        height: 1
        color: Qt.alpha(theme.foreground, 0.12)
    }
}
