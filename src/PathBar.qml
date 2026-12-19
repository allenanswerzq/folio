import QtQuick
import QtQuick.Templates as T
import QtQuick.Layouts

// The breadcrumb path from the left edge; view buttons on the right. Back and
// forward are keys (Alt+← / Alt+→) and the mouse's thumb buttons.
Rectangle {
    id: bar

    property string viewMode: "grid"
    // Ctrl+L: the path as text to edit. Enter goes there (or connects to a
    // server's address), Escape cancels, Tab completes a folder name.
    property bool editing: false
    // The right pane of a split has a close button (Ctrl+W).
    property bool closable: false
    signal closeRequested()
    // Drawn along the bottom edge (with top border and upward-opening menus)
    // when true, or along the top edge when false.
    property bool atBottom: false
    // The window's last bar has a quiet ? before its buttons, for finding the
    // shortcuts without knowing the key that shows them.
    property bool showsHelp: false
    // In single-tab mode, offer a compact + button to open a second tab.
    property bool showsNewTab: false
    // Active Vim chord prefix (d, y, g) or visual selection state.
    property string pendingKey: ""
    property bool visualMode: false
    signal helpRequested()
    signal newTabRequested()
    signal cycleView()
    signal editDone()

    function editPath() {
        pathField.text = backend.typedPath()
        editing = true
        pathField.forceActiveFocus()
        pathField.selectAll()
    }
    function stopEditing() {
        editing = false
        editDone()
    }
    // Opens one of the bar's menus with the keyboard in it. A path being
    // typed, here or in the pane keys go to, is put away first: left to
    // lose its focus to the menu, it would hand the keyboard back to the
    // files from under the open menu.
    function openMenu(menu, button) {
        const pane = T.ApplicationWindow.window ? T.ApplicationWindow.window.activePane : null
        if (pane && pane.editingPath)
            pane.focusView()
        if (editing)
            stopEditing()
        let menuHeight = menu.implicitHeight > 0 ? menu.implicitHeight : menu.height
        if (menuHeight <= 0) {
            menuHeight = menu.topPadding + menu.bottomPadding
            for (let i = 0; i < menu.count; ++i) {
                const entry = menu.itemAt(i)
                if (entry && entry.visible)
                    menuHeight += entry.implicitHeight > 0 ? entry.implicitHeight : 32
            }
        }
        const y = atBottom ? -menuHeight - 4 : button.height + 4
        menu.popup(button, LayoutMirroring.enabled ? button.width - menu.width : 0, y)
    }

    // /: search this folder and every folder below it, as you type. The
    // results replace the folder until Escape, or until going elsewhere.
    readonly property bool searching: backend.folder.query.length > 0 || searchFocused
    readonly property bool searchFocused: searchField.activeFocus
    function search() {
        searchField.forceActiveFocus()
        searchField.selectAll()
    }
    // Each sort order, shared with SortMenu once it's loaded, so the toolbar
    // button and S / Shift+S work without creating the menu at startup.
    readonly property var sortOrders: [
        { mode: "name", label: qsTr("Name"), glyph: "sort-name", tip: qsTr("Sorted by name") },
        { mode: "kind", label: qsTr("Kind"), glyph: "sort-kind", tip: qsTr("Sorted by kind") },
        { mode: "modified", label: qsTr("Newest"), glyph: "sort-newest", tip: qsTr("Newest first") },
        { mode: "oldest", label: qsTr("Oldest"), glyph: "sort-oldest", tip: qsTr("Oldest first") },
        { mode: "size", label: qsTr("Size"), glyph: "sort-size", tip: qsTr("Biggest first") }
    ]
    readonly property var currentSort: sortOrders.find(o => o.mode === backend.folder.sortMode) || sortOrders[0]
    // S and Shift+S, through the sort orders.
    function stepSort(by) {
        const i = sortOrders.findIndex(o => o.mode === backend.folder.sortMode)
        backend.chooseSort(sortOrders[(i + by + sortOrders.length) % sortOrders.length].mode)
    }
    function endSearch() {
        searchDelay.stop()
        searchField.text = ""
        backend.folder.query = ""
        editDone()
    }
    Timer {
        id: searchDelay
        interval: 150
        onTriggered: backend.folder.query = searchField.text.trim()
    }
    // Going to another folder ends the search there.
    Connections {
        target: backend.folder
        function onQueryChanged() { if (backend.folder.query === "" && !searchField.activeFocus) searchField.text = "" }
    }

    // Transparent: the window draws one bar across the whole edge, so the
    // path bars of one or two panes read as part of it.
    color: "transparent"
    implicitHeight: Math.round(26 * theme.textScale)
    readonly property int buttonSize: Math.round(20 * theme.textScale)
    readonly property real buttonGlyph: 13

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: bar.width < 400 ? 8 : 12
        // A file chooser's buttons sit as close to the window's edges as
        // the bar's own sit to the top.
        anchors.rightMargin: bar.width < 400 ? 6 : 8
        spacing: 2


        PlainField {
            id: pathField
            Layout.fillWidth: true
            Layout.preferredHeight: Math.round(20 * theme.textScale)
            visible: bar.editing
            font.pixelSize: Math.round(12 * theme.textScale)
            leftPadding: 7
            rightPadding: 7
            topPadding: 1
            bottomPadding: 1
            placeholderText: qsTr("A folder, or a server's address like sftp://host/")
            onAccepted: {
                if (backend.goTyped(text))
                    bar.stopEditing()
            }
            Keys.onEscapePressed: bar.stopEditing()
            Keys.onTabPressed: {
                text = backend.completePath(text)
                cursorPosition = text.length
            }
            onActiveFocusChanged: if (!activeFocus && bar.editing) bar.stopEditing()
        }

        PlainField {
            id: searchField
            Layout.fillWidth: true
            Layout.preferredHeight: Math.round(20 * theme.textScale)
            visible: bar.searching && !bar.editing
            font.pixelSize: Math.round(12 * theme.textScale)
            topPadding: 1
            bottomPadding: 1
            // Room at the end for where it searches; padding isn't mirrored.
            readonly property int scopeRoom: scope.visible ? scope.implicitWidth + 18 : 8
            leftPadding: LayoutMirroring.enabled ? scopeRoom + searchingSpinner.room : 8
            rightPadding: LayoutMirroring.enabled ? 8 : scopeRoom + searchingSpinner.room
            // Turning while the search goes through the folders, beside
            // where it searches.
            Spinner {
                id: searchingSpinner
                readonly property int room: visible ? width + 10 : 0
                visible: backend.folder.loading && backend.folder.query.length > 0
                anchors.right: scope.visible ? scope.left : parent.right
                anchors.rightMargin: 8
                anchors.verticalCenter: parent.verticalCenter
            }
            // Where it searches, at the end of the field. Unlike a
            // placeholder, it stays while typing. Plugins' views have
            // nothing below them.
            FolioText {
                id: scope
                visible: searchField.width >= 260
                // Recents, Trash and plugins' views are named in C++, which
                // retranslating QML doesn't redo.
                readonly property string here: {
                    translator.language
                    return backend.crumbs.length > 0 ? backend.crumbs[backend.crumbs.length - 1].name : ""
                }
                anchors.right: parent.right
                anchors.rightMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                text: backend.path.startsWith("plugin:") ? qsTr("Search %1").arg(here) : qsTr("Search %1 and below").arg(here)
                textFormat: Text.PlainText
                color: theme.secondaryForeground
                size: 11
            }
            onTextEdited: searchDelay.restart()
            // Enter or ↓ goes to the results, leaving the search up.
            function toResults() {
                searchDelay.stop()
                backend.folder.query = text.trim()
                if (backend.folder.query === "")
                    bar.endSearch()
                else
                    bar.editDone()
            }
            onAccepted: toResults()
            Keys.onDownPressed: toResults()
            Keys.onEscapePressed: bar.endSearch()
        }

        Flickable {
            visible: !bar.editing && !bar.searching
            Layout.fillWidth: true
            Layout.fillHeight: true
            contentWidth: Math.max(width, crumbs.implicitWidth)
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            // Long paths keep their end in view; that's where you are.
            // Mirrored, the end is on the left.
            function revealEnd() { contentX = LayoutMirroring.enabled ? 0 : Math.max(0, contentWidth - width) }
            onContentWidthChanged: revealEnd()
            onWidthChanged: revealEnd()
            LayoutMirroring.onEnabledChanged: revealEnd()

            Row {
                id: crumbs
                // A Row isn't placed by its Flickable, so it's moved to the
                // right edge by hand when mirrored.
                x: LayoutMirroring.enabled ? parent.width - width : 0
                anchors.verticalCenter: parent.verticalCenter
                spacing: 5

                Repeater {
                    // Recents, Trash and plugins' views are named in C++, which
                    // retranslating QML doesn't redo.
                    model: { translator.language; return backend.crumbs }
                    Row {
                        id: crumb
                        required property var modelData
                        required property int index
                        readonly property bool last: index === backend.crumbs.length - 1
                        spacing: 6
                        FolioText {
                            // No separator after / itself: "/ run", not "/ / run".
                            visible: crumb.index > 0 && !(crumb.index === 1 && backend.crumbs[0].name === "/")
                            text: "/"
                            color: Qt.alpha(theme.foreground, 0.35)
                            size: 12
                        }
                        FolioText {
                            text: crumb.modelData.name
                            textFormat: Text.PlainText
                            color: crumb.last ? theme.brightForeground : crumbMouse.containsMouse ? theme.foreground : theme.secondaryForeground
                            size: 12
                            font.weight: crumb.last ? Font.DemiBold : Font.Normal
                            MouseArea {
                                id: crumbMouse
                                anchors.fill: parent
                                anchors.margins: -3
                                hoverEnabled: true
                                // The folder you're in opens the path for typing, as Ctrl+L does.
                                cursorShape: crumb.last ? Qt.IBeamCursor : Qt.PointingHandCursor
                                onClicked: crumb.last ? bar.editPath() : backend.navigate(crumb.modelData.path)
                            }
                        }
                    }
                }
            }
        }

        Item { implicitWidth: 6 }
        Rectangle {
            visible: bar.visualMode
            implicitWidth: visualLabel.implicitWidth + 10
            implicitHeight: Math.round(16 * theme.textScale)
            radius: Math.min(3, theme.radius)
            color: Qt.alpha(theme.accent, 0.16)
            border.width: 1
            border.color: Qt.alpha(theme.accent, 0.45)
            FolioText {
                id: visualLabel
                anchors.centerIn: parent
                text: "VISUAL"
                color: theme.accent
                size: 10
                font.weight: Font.DemiBold
                font.letterSpacing: 0.6
            }
        }
        Rectangle {
            visible: bar.pendingKey.length > 0
            implicitWidth: Math.max(Math.round(18 * theme.textScale), chordLabel.implicitWidth + 8)
            implicitHeight: Math.round(16 * theme.textScale)
            radius: Math.min(3, theme.radius)
            color: Qt.alpha(theme.foreground, 0.08)
            border.width: 1
            border.color: Qt.alpha(theme.foreground, 0.22)
            FolioText {
                id: chordLabel
                anchors.centerIn: parent
                text: bar.pendingKey
                color: theme.accent
                size: 11
                font.weight: Font.DemiBold
            }
        }
        // First of the buttons, before those for the folder shown.
        T.AbstractButton {
            id: help
            visible: bar.showsHelp
            // As wide as the buttons beside it, the ? itself smaller.
            implicitWidth: bar.buttonSize
            implicitHeight: bar.buttonSize
            focusPolicy: Qt.NoFocus
            hoverEnabled: true
            text: qsTr("Keyboard shortcuts")
            Accessible.name: text
            onClicked: bar.helpRequested()
            FolioToolTip {
                visible: help.hovered
                text: help.text
            }
            contentItem: Item {
                Rectangle {
                    anchors.centerIn: parent
                    width: Math.round(16 * theme.textScale)
                    height: Math.round(16 * theme.textScale)
                    radius: width / 2
                    color: "transparent"
                    border.width: 1
                    border.color: help.hovered ? theme.foreground : Qt.alpha(theme.secondaryForeground, 0.4)
                    FolioText {
                        anchors.centerIn: parent
                        text: "?"
                        size: 10
                        color: help.hovered ? theme.foreground : Qt.alpha(theme.secondaryForeground, 0.6)
                    }
                }
            }
            background: null
        }
        IconButton {
            visible: bar.showsNewTab
            implicitWidth: bar.buttonSize
            implicitHeight: bar.buttonSize
            glyphSize: bar.buttonGlyph
            glyph: "plus"
            text: qsTr("New tab")
            onClicked: bar.newTabRequested()
        }
        // In a file chooser, the app's filters when it gives a choice of
        // them: a menu under the button, which names the one in use on
        // hover. The right pane of a split leaves them to the left one.
        IconButton {
            id: filterButton
            visible: !!chooser && chooser.filters.length > 1 && !bar.closable
            implicitWidth: bar.buttonSize
            implicitHeight: bar.buttonSize
            glyphSize: bar.buttonGlyph
            glyph: "filter"
            text: chooser ? chooser.filters[chooser.filter] || "" : ""
            active: filterMenu.visible
            // A second click closes it, as the sort button's does.
            onClicked: filterMenu.visible ? filterMenu.close() : bar.openMenu(filterMenu, filterButton)
            FolioMenu {
                id: filterMenu
                // A press on the button is left to its click, which closes it.
                closePolicy: T.Popup.CloseOnEscape | T.Popup.CloseOnPressOutsideParent
                Repeater {
                    model: chooser ? chooser.filters : []
                    FolioMenuItem {
                        required property int index
                        required property string modelData
                        text: modelData
                        checked: index === chooser.filter
                        onTriggered: chooser.filter = index
                    }
                }
            }
        }
        // Shows the current view; clicking moves to the next one.
        IconButton {
            implicitWidth: bar.buttonSize
            implicitHeight: bar.buttonSize
            glyphSize: bar.buttonGlyph
            glyph: bar.viewMode
            // Names what a click does, like the buttons beside it.
            text: bar.viewMode === "columns" ? qsTr("Show as list")
                : bar.viewMode === "list" ? qsTr("Show as grid")
                : qsTr("Show as columns")
            onClicked: bar.cycleView()
        }
        T.AbstractButton {
            id: sortButton
            objectName: "pathBarSortButton"
            readonly property bool active: !!sortMenuLoader.item && sortMenuLoader.item.visible
            readonly property bool showLabel: bar.width >= 320
            implicitWidth: showLabel ? sortButtonRow.implicitWidth + 10 : bar.buttonSize
            implicitHeight: bar.buttonSize
            focusPolicy: Qt.NoFocus
            hoverEnabled: true
            // Shows the order in use, and says it on hover.
            text: bar.currentSort.tip
            Accessible.name: text
            // Under the button, reaching toward the files.
            // A second click closes it.
            onClicked: {
                if (sortMenuLoader.item && sortMenuLoader.item.visible) {
                    sortMenuLoader.item.close()
                } else {
                    sortMenuLoader.active = true
                    bar.openMenu(sortMenuLoader.item, sortButton)
                }
            }
            HoverHandler { cursorShape: Qt.PointingHandCursor }
            FolioToolTip {
                visible: sortButton.hovered && !sortButton.active
                text: sortButton.text
            }
            background: Rectangle {
                radius: Math.min(6, theme.radius)
                color: sortButton.active ? Qt.alpha(theme.accent, 0.18)
                     : sortButton.hovered ? Qt.alpha(theme.foreground, 0.08)
                     : "transparent"
            }
            contentItem: Item {
                Row {
                    id: sortButtonRow
                    anchors.centerIn: parent
                    spacing: 4
                    Glyph {
                        anchors.verticalCenter: parent.verticalCenter
                        name: bar.currentSort.glyph
                        size: bar.buttonGlyph
                        color: sortButton.active ? theme.accent
                             : sortButton.hovered ? theme.foreground : theme.secondaryForeground
                    }
                    FolioText {
                        objectName: "pathBarSortLabel"
                        visible: sortButton.showLabel
                        anchors.verticalCenter: parent.verticalCenter
                        text: bar.currentSort.label
                        size: 11
                        color: sortButton.active ? theme.accent
                             : sortButton.hovered ? theme.foreground : theme.secondaryForeground
                    }
                }
            }
        }
        // Ctrl+F opens the filters from the keyboard, the name field
        // included: the funnel, like the buttons beside it, takes no Tab.
        Shortcut {
            sequence: "Ctrl+F"
            enabled: filterButton.visible && !filterMenu.visible
            onActivated: bar.openMenu(filterMenu, filterButton)
        }
        IconButton {
            visible: bar.closable
            implicitWidth: bar.buttonSize
            implicitHeight: bar.buttonSize
            glyphSize: bar.buttonGlyph
            glyph: "close"
            text: qsTr("Close this pane")
            onClicked: bar.closeRequested()
        }
    }

    Loader {
        id: sortMenuLoader
        active: false
        visible: false
        source: "SortMenu.qml"
        onLoaded: {
            item.orders = Qt.binding(() => bar.sortOrders)
            // A press on the button it opens under is left to the button's
            // click, which closes it.
            item.closePolicy = T.Popup.CloseOnEscape | T.Popup.CloseOnPressOutsideParent
        }
    }

    Rectangle {
        y: bar.atBottom ? 0 : parent.height - 1
        width: parent.width
        height: 1
        color: Qt.alpha(theme.foreground, 0.12)
    }
}
