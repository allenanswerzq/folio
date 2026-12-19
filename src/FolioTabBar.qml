import QtQuick
import QtQuick.Templates as T
import QtQuick.Layouts

// Tmux-style numbered tab strip across the top of the window: matches the
// terminal's border padding, seamless background, blue session badge, flat
// numbered tabs (1:name 2:name ...), active sort indicator, and + button.
Rectangle {
    id: tabBar

    property var tabs: []
    property int currentIndex: 0
    property string sortMode: "name"
    signal tabSelected(int index)
    signal tabCloseRequested(int index)
    signal newTabRequested()
    signal sortCycleRequested()
    signal sortCycleBackwardRequested()

    readonly property var sortOrders: [
        { mode: "name", label: qsTr("Name"), glyph: "sort-name", tip: qsTr("Sorted by name") },
        { mode: "kind", label: qsTr("Kind"), glyph: "sort-kind", tip: qsTr("Sorted by kind") },
        { mode: "modified", label: qsTr("Newest"), glyph: "sort-newest", tip: qsTr("Newest first") },
        { mode: "oldest", label: qsTr("Oldest"), glyph: "sort-oldest", tip: qsTr("Oldest first") },
        { mode: "size", label: qsTr("Size"), glyph: "sort-size", tip: qsTr("Biggest first") }
    ]
    readonly property var currentSort: sortOrders.find(o => o.mode === sortMode) || sortOrders[0]

    readonly property int topPad: 14
    readonly property int sidePad: width < 300 ? 8 : 14
    readonly property int rowHeight: Math.round(19 * theme.textScale)

    color: theme.background
    implicitHeight: topPad + rowHeight + 2

    RowLayout {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.topMargin: tabBar.topPad
        anchors.leftMargin: tabBar.sidePad
        anchors.rightMargin: tabBar.sidePad
        height: tabBar.rowHeight
        spacing: 8

        // Tmux-style session badge on the left (#[fg=black,bg=blue,bold] #S ).
        Rectangle {
            Layout.alignment: Qt.AlignVCenter
            implicitWidth: badgeRow.implicitWidth + 12
            implicitHeight: tabBar.rowHeight
            radius: 0
            color: theme.blue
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
                    size: 12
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
                spacing: 2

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
                        readonly property bool showClose: tabBar.tabs.length > 1 && (tabHover.hovered || closeButton.hovered)

                        height: tabRow.height
                        width: Math.min(Math.round(190 * theme.textScale), Math.max(56, Math.round(tabFlick.width * 0.6)), tabContent.implicitWidth + 12)
                        onActiveChanged: if (active) Qt.callLater(() => tabFlick.ensureVisible(tab))

                        Rectangle {
                            anchors.fill: parent
                            radius: 2
                            color: tabHover.hovered ? Qt.alpha(theme.blue, 0.12) : "transparent"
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
                            anchors.leftMargin: 6
                            anchors.rightMargin: 6
                            spacing: 0

                            FolioText {
                                text: (tab.index + 1) + ":"
                                color: tab.active || tabHover.hovered ? theme.blue : theme.muted
                                size: 12
                                font.weight: tab.active ? Font.Bold : Font.Normal
                            }
                            FolioText {
                                Layout.fillWidth: true
                                Layout.maximumWidth: Math.round(148 * theme.textScale)
                                Layout.rightMargin: tab.showClose ? 4 : 0
                                text: tab.label
                                textFormat: Text.PlainText
                                elide: Text.ElideMiddle
                                color: tab.active || tabHover.hovered ? theme.blue : theme.muted
                                size: 12
                                font.weight: tab.active ? Font.Bold : Font.Normal
                            }
                            T.AbstractButton {
                                id: closeButton
                                visible: tab.showClose
                                implicitWidth: Math.round(14 * theme.textScale)
                                implicitHeight: Math.round(14 * theme.textScale)
                                focusPolicy: Qt.NoFocus
                                hoverEnabled: true
                                text: qsTr("Close tab")
                                Accessible.name: text
                                onClicked: tabBar.tabCloseRequested(tab.index)
                                background: Rectangle {
                                    radius: 2
                                    color: closeButton.hovered ? Qt.alpha(theme.blue, 0.2) : "transparent"
                                }
                                contentItem: Item {
                                    Glyph {
                                        anchors.centerIn: parent
                                        name: "close"
                                        size: 9
                                        stroke: 1.8
                                        color: closeButton.hovered ? theme.blue : theme.muted
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        // Active sort order indicator on the right (tmux status-right style).
        T.AbstractButton {
            id: sortIndicator
            objectName: "sortIndicator"
            Layout.alignment: Qt.AlignVCenter
            implicitWidth: sortRow.implicitWidth + 10
            implicitHeight: tabBar.rowHeight
            focusPolicy: Qt.NoFocus
            hoverEnabled: true
            text: tabBar.currentSort.label
            Accessible.name: tabBar.currentSort.tip
            onClicked: tabBar.sortCycleRequested()
            TapHandler {
                acceptedButtons: Qt.RightButton
                onTapped: tabBar.sortCycleBackwardRequested()
            }
            HoverHandler { cursorShape: Qt.PointingHandCursor }
            FolioToolTip {
                visible: sortIndicator.hovered
                text: tabBar.currentSort.tip + " (S)"
            }
            background: Rectangle {
                radius: 2
                color: sortIndicator.hovered ? Qt.alpha(theme.blue, 0.14) : "transparent"
            }
            contentItem: Item {
                Row {
                    id: sortRow
                    anchors.centerIn: parent
                    spacing: 4
                    Glyph {
                        anchors.verticalCenter: parent.verticalCenter
                        name: tabBar.currentSort.glyph
                        size: 11
                        stroke: 1.7
                        color: sortIndicator.hovered ? theme.blue : theme.muted
                    }
                    FolioText {
                        objectName: "sortIndicatorLabel"
                        anchors.verticalCenter: parent.verticalCenter
                        text: tabBar.currentSort.label
                        color: sortIndicator.hovered ? theme.foreground : theme.blue
                        size: 11
                        font.weight: Font.Medium
                    }
                }
            }
        }

        T.AbstractButton {
            id: newTabButton
            Layout.alignment: Qt.AlignVCenter
            implicitWidth: tabBar.rowHeight
            implicitHeight: tabBar.rowHeight
            focusPolicy: Qt.NoFocus
            hoverEnabled: true
            text: qsTr("New tab")
            Accessible.name: text
            onClicked: tabBar.newTabRequested()
            HoverHandler { cursorShape: Qt.PointingHandCursor }
            FolioToolTip {
                visible: newTabButton.hovered
                text: newTabButton.text
            }
            background: Rectangle {
                radius: 2
                color: newTabButton.hovered ? Qt.alpha(theme.blue, 0.14) : "transparent"
            }
            contentItem: Item {
                Glyph {
                    anchors.centerIn: parent
                    name: "plus"
                    size: 12
                    stroke: 1.8
                    color: newTabButton.hovered ? theme.blue : theme.muted
                }
            }
        }
    }
}
