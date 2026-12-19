import QtQuick
import QtQuick.Templates as T
import QtQuick.Layouts
import QtCore

// The window: one bar across the top, under it the sidebar, one folder pane
// or two side by side (Ctrl+Alt+N splits, Ctrl+W closes the right one).
// Each pane's path sits in the bar above its files; the sidebar follows
// the pane used last.
T.ApplicationWindow {
    id: win
    // A file chooser's window is a dialog, the size of GTK's.
    width: chooser ? 875 : 1280
    height: chooser ? 600 : 800
    minimumWidth: 260
    minimumHeight: 240
    visible: true
    // The backend's title (Home, Trash) is translated in C++, which
    // retranslating QML doesn't redo, so the language is read here too.
    title: {
        translator.language
        if (chooser && chooser.title.length > 0)
            return chooser.title
        return activePane && activePane.paneBackend.title.length > 0 ? activePane.paneBackend.title : qsTr("Files")
    }
    color: theme.background

    // Right-to-left languages mirror the window, its menus and tooltips
    // included: they live in the window's overlay, outside its other items.
    // The Translator sets the application's layout direction.
    LayoutMirroring.enabled: Qt.application.layoutDirection === Qt.RightToLeft
    LayoutMirroring.childrenInherit: true

    // Hyprland sizes a new window only once it's on screen: the first frames
    // are drawn at the size asked for above (or the compositor's first
    // guess), then the real size arrives and everything moves. The contents
    // stay hidden until that size is in, or until it's clear none is coming,
    // so they first appear where they'll stay. Until then they take no
    // clicks or keys either, so nothing acts on files no one can see yet.
    property bool settled: false
    onSettledChanged: activePane.focusView()
    property bool drawn: false
    onFrameSwapped: if (!drawn) { drawn = true; settleTimer.start() }
    onWidthChanged: if (drawn) settled = true
    onHeightChanged: if (drawn) settled = true
    Timer { id: settleTimer; interval: 150; onTriggered: win.settled = true }

    property bool helpVisible: false
    // The shortcuts take the keyboard while they're shown, and give it back
    // to the files.
    onHelpVisibleChanged: {
        if (helpVisible) {
            if (help.item)
                help.item.forceActiveFocus()
        } else {
            activePane.focusView()
        }
    }
    // Columns on a first launch; after that, whichever view was used last.
    property string viewMode: "columns"
    property real zoom: 1
    // Always hidden by default when a window opens so folders get the full
    // width; Ctrl+E shows or hides it for the current window.
    property bool sidebarShown: false
    property bool sidebarLoaded: false
    // Path bar sits at the bottom by default for a minimal tmux/Vim feel
    // (while the tab strip stays on top); set barAtBottom=false in folio.conf
    // or press Ctrl+Shift+B to move the path bar back to the top.
    property bool barAtBottom: true
    onSidebarShownChanged: {
        if (sidebarShown)
            sidebarLoaded = true
        else if (sidebarLoader.item && sidebarLoader.item.activeFocus && activePane)
            activePane.focusView()
    }
    function toggleSidebar() {
        sidebarShown = !sidebarShown
        if (sidebarShown)
            Qt.callLater(() => { if (sidebarLoader.item) sidebarLoader.item.focusSidebar() })
        else if (activePane)
            activePane.focusView()
    }

    // The pane keys, the sidebar and the details go to.
    property var activePane: leftPane
    // Tabs on the left side of the window. The initial tab is `leftPane`;
    // Ctrl+T opens additional FolderPanes hosted inside `tabHost`.
    property var tabs: [leftPane]
    property int currentTab: 0
    readonly property int tabCount: tabs.length
    readonly property var currentPane: tabs.length > 0 ? tabs[Math.max(0, Math.min(currentTab, tabs.length - 1))] : leftPane
    // The right pane while the window is split.
    property var rightPane: null
    readonly property bool split: rightPane !== null
    // Whether keys are going into a text field. The right pane can go before
    // the window does when it closes, leaving activePane null.
    readonly property bool typing: (!!activePane && activePane.typing) || (!!chooserBar.item && chooserBar.item.typing)

    // The process works in the folder the window used last shows, in the
    // pane used last, for Omarchy's terminal key to open there.
    onActiveChanged: if (active && activePane) activePane.paneBackend.keepWorkingDirectory()
    onActivePaneChanged: if (active && activePane) activePane.paneBackend.keepWorkingDirectory()

    // Remembers the view between launches (~/.config/folio/folio.conf).
    Settings {
        property alias viewMode: win.viewMode
        property alias zoom: win.zoom
        property alias barAtBottom: win.barAtBottom
    }

    // Ctrl+T: open a new tab starting at `folder` (defaults to the active
    // pane's folder) and switch to it.
    function openTab(folder) {
        if (chooser)
            return null
        const target = folder && folder.length > 0 ? folder : activePane.paneBackend.path
        const pane = windows.openTab(win, target)
        if (!pane)
            return null
        pane.parent = tabHost
        pane.anchors.fill = tabHost
        pane.barLeft = Qt.binding(() => sidebarLoader.visible ? sidebarLoader.width + 1 : 0)
        pane.viewMode = activePane.viewMode
        pane.zoom = activePane.zoom
        tabs = tabs.concat([pane])
        currentTab = tabs.length - 1
        pane.visible = Qt.binding(() => win.currentPane === pane)
        pane.enabled = Qt.binding(() => pane.visible)
        activePane = pane
        pane.focusView()
        return pane
    }
    function selectTab(index) {
        if (index < 0 || index >= tabs.length)
            return
        currentTab = index
        const pane = tabs[currentTab]
        activePane = pane
        pane.focusView()
    }
    function nextTab() {
        if (tabs.length > 1)
            selectTab((currentTab + 1) % tabs.length)
    }
    function prevTab() {
        if (tabs.length > 1)
            selectTab((currentTab - 1 + tabs.length) % tabs.length)
    }
    function closeTab(index) {
        if (tabs.length <= 1 || index < 0 || index >= tabs.length)
            return
        const closing = tabs[index]
        const nextTabs = tabs.slice(0, index).concat(tabs.slice(index + 1))
        const wasActive = activePane === closing
        let nextIndex = currentTab
        if (index < currentTab)
            nextIndex = currentTab - 1
        else if (index === currentTab)
            nextIndex = Math.min(index, nextTabs.length - 1)
        currentTab = nextIndex
        tabs = nextTabs
        if (wasActive)
            activePane = tabs[currentTab]
        if (closing === leftPane) {
            if (closing.paneBackend.previewing)
                closing.paneBackend.togglePreview("")
            closing.visible = false
            closing.enabled = false
            windows.scheduleReclaim()
        } else {
            windows.closeTab(win, closing)
        }
        if (activePane)
            activePane.focusView()
    }

    // Ctrl+Alt+N: a second pane on the right, starting where the active
    // one is. Pressed again, it moves the keyboard there.
    function openSplit() {
        if (!rightPane) {
            rightPane = windows.openSplit(win, activePane.paneBackend.path)
            if (!rightPane)
                return
            rightPane.parent = splitHost
            rightPane.anchors.fill = splitHost
            rightPane.closable = true
            rightPane.viewMode = activePane.viewMode
            rightPane.zoom = activePane.zoom
            rightPane.closeRequested.connect(closeSplit)
        }
        rightPane.focusView()
    }
    function closeSplit() {
        if (!rightPane)
            return
        activePane = currentPane
        rightPane = null
        windows.closeSplit(win)
        currentPane.focusView()
    }

    Shortcut { sequence: "?"; enabled: !win.typing || win.helpVisible; onActivated: win.helpVisible = !win.helpVisible }
    Shortcut { sequence: "Escape"; enabled: win.helpVisible; onActivated: win.helpVisible = false }
    Shortcut { sequence: "Q"; enabled: !win.typing; onActivated: win.close() }
    Shortcut { sequence: "Ctrl+T"; enabled: !chooser && !win.typing; onActivated: win.openTab(activePane.paneBackend.path) }
    Shortcut { sequence: "Ctrl+Alt+N"; enabled: !win.typing; onActivated: win.openSplit() }
    Shortcut { sequence: "Ctrl+W"; enabled: !win.typing && (win.split || win.tabCount > 1); onActivated: win.split ? win.closeSplit() : win.closeTab(win.currentTab) }
    Shortcut { sequence: "Ctrl+E"; enabled: !win.typing; onActivated: win.toggleSidebar() }
    Shortcut { sequence: "Ctrl+Shift+B"; enabled: !win.typing; onActivated: win.barAtBottom = !win.barAtBottom }
    Shortcut { sequences: ["Ctrl+]", "Ctrl+Tab", "Ctrl+PgDown"]; enabled: !chooser && !win.typing && win.tabCount > 1; onActivated: win.nextTab() }
    Shortcut { sequences: ["Ctrl+[", "Ctrl+Shift+Backtab", "Ctrl+Shift+Tab", "Ctrl+PgUp"]; enabled: !chooser && !win.typing && win.tabCount > 1; onActivated: win.prevTab() }
    Shortcut { sequence: "Alt+1"; enabled: !chooser && !win.typing && win.tabCount > 1; onActivated: win.selectTab(0) }
    Shortcut { sequence: "Alt+2"; enabled: !chooser && !win.typing && win.tabCount > 1; onActivated: win.selectTab(1) }
    Shortcut { sequence: "Alt+3"; enabled: !chooser && !win.typing && win.tabCount > 2; onActivated: win.selectTab(2) }
    Shortcut { sequence: "Alt+4"; enabled: !chooser && !win.typing && win.tabCount > 3; onActivated: win.selectTab(3) }
    Shortcut { sequence: "Alt+5"; enabled: !chooser && !win.typing && win.tabCount > 4; onActivated: win.selectTab(4) }
    Shortcut { sequence: "Alt+6"; enabled: !chooser && !win.typing && win.tabCount > 5; onActivated: win.selectTab(5) }
    Shortcut { sequence: "Alt+7"; enabled: !chooser && !win.typing && win.tabCount > 6; onActivated: win.selectTab(6) }
    Shortcut { sequence: "Alt+8"; enabled: !chooser && !win.typing && win.tabCount > 7; onActivated: win.selectTab(7) }
    Shortcut { sequence: "Alt+9"; enabled: !chooser && !win.typing && win.tabCount > 1; onActivated: win.selectTab(win.tabCount - 1) }
    // Tab moves the keyboard: sidebar, left pane and its details column
    // (while there's an app to pick there), right pane and its details, and
    // around. Shift+Tab goes back.
    Shortcut { sequence: "Tab"; enabled: !win.typing; onActivated: win.moveKeyboard(1) }
    Shortcut { sequence: "Shift+Backtab"; enabled: !win.typing; onActivated: win.moveKeyboard(-1) }
    function moveKeyboard(step) {
        // A file chooser's bar is the last stop: its name, or its answer.
        const bar = chooserBar.item
        // Each pane, then its details, the same way round whichever has the
        // keyboard.
        const sidebarItem = sidebarLoader.visible ? sidebarLoader.item : null
        const stops = sidebarItem ? [sidebarItem] : []
        const details = []
        for (const pane of split ? [currentPane, rightPane] : [currentPane]) {
            stops.push(pane)
            if (pane.details && pane.details.takesKeyboard) {
                stops.push(pane.details)
                details.push(pane.details)
            }
        }
        if (bar)
            stops.push(bar)
        const here = sidebarItem && sidebarItem.activeFocus ? sidebarItem : details.find(d => d.hasKeyboard)
                     ?? (bar && bar.hasKeyboard ? bar : activePane)
        const next = stops[(stops.indexOf(here) + step + stops.length) % stops.length]
        if (next === sidebarItem)
            sidebarItem.focusSidebar()
        else if (details.includes(next))
            next.focusKeyboard()
        else if (next === bar)
            bar.focusKeyboard()
        else
            next.focusView()
    }

    Item {
        anchors.fill: parent
        enabled: win.settled
        opacity: win.settled ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 100 } }
        // A file chooser cancels on Escape that nothing inside wanted.
        Keys.enabled: !!chooser
        Keys.onEscapePressed: chooser.cancel()

        // Compact tmux-style tab bar across the top once a second tab opens.
        readonly property int tabBarHeight: !chooser && win.tabCount > 1 ? tabBar.implicitHeight : 0
        // Compact path bar; panes' PathBars draw over it (bottom or top).
        readonly property int barHeight: Math.round(26 * theme.textScale)
        readonly property int chooserHeight: chooserBar.item ? chooserBar.item.barHeight : 0
        FolioTabBar {
            id: tabBar
            objectName: "tabBar"
            z: 1
            visible: !chooser && win.tabCount > 1
            height: implicitHeight
            y: 0
            width: parent.width
            tabs: win.tabs
            currentIndex: win.currentTab
            sortMode: win.activePane ? win.activePane.paneBackend.folder.sortMode : "name"
            onTabSelected: (index) => win.selectTab(index)
            onTabCloseRequested: (index) => win.closeTab(index)
            onNewTabRequested: win.openTab(win.activePane.paneBackend.path)
            onSortCycleRequested: if (win.activePane) win.activePane.stepSort(1)
            onSortCycleBackwardRequested: if (win.activePane) win.activePane.stepSort(-1)
        }
        Rectangle {
            y: win.barAtBottom ? parent.height - parent.chooserHeight - height : parent.tabBarHeight
            width: parent.width
            height: parent.barHeight
            color: theme.background
            Rectangle {
                y: win.barAtBottom ? 0 : parent.height - 1
                width: parent.width
                height: 1
                color: Qt.alpha(theme.foreground, 0.12)
            }
        }

        RowLayout {
            anchors.fill: parent
            anchors.topMargin: parent.tabBarHeight
            anchors.bottomMargin: parent.chooserHeight
            spacing: 0

            Loader {
                id: sidebarLoader
                active: win.sidebarLoaded
                visible: win.sidebarShown && active
                source: "Sidebar.qml"
                Layout.topMargin: win.barAtBottom ? 0 : parent.parent.barHeight
                Layout.bottomMargin: win.barAtBottom ? parent.parent.barHeight : 0
                Layout.preferredWidth: Math.min(Math.round(160 * theme.textScale), Math.max(115, Math.round(win.width * 0.38)))
                Layout.fillHeight: true
                onLoaded: {
                    item.objectName = "sidebar"
                    item.target = Qt.binding(() => win.activePane ? win.activePane.paneBackend : backend)
                    if (win.sidebarShown)
                        Qt.callLater(() => { if (sidebarLoader.item && win.sidebarShown) sidebarLoader.item.focusSidebar() })
                }
            }
            Connections {
                target: sidebarLoader.item
                function onFinished() { win.activePane.focusView() }
                function onPlaceChosen(path) { win.activePane.startAt(path) }
                function onRenameRequested(path) { win.activePane.renameFolder(path) }
                function onDeleteRequested(path) { win.activePane.confirmDelete([path]) }
                function onTrashRequested(path) { win.activePane.paneFileOps.trash([path]) }
                function onFormatRequested(disk) { win.activePane.formatDrive(disk) }
            }
            Rectangle {
                visible: sidebarLoader.visible
                Layout.topMargin: win.barAtBottom ? 0 : parent.parent.barHeight
                Layout.bottomMargin: win.barAtBottom ? parent.parent.barHeight : 0
                Layout.fillHeight: true
                implicitWidth: 1
                color: Qt.alpha(theme.foreground, 0.12)
            }

            Item {
                id: tabHost
                Layout.fillWidth: true
                Layout.fillHeight: true

                FolderPane {
                    id: leftPane
                    anchors.fill: parent
                    visible: win.currentPane === leftPane
                    enabled: visible
                    barLeft: sidebarLoader.visible ? sidebarLoader.width + 1 : 0
                    focus: true
                }
            }

            // openSplit() puts the right pane of a split here. Between the
            // panes the divider runs up through the top bar, so each path
            // reads as belonging to the files below it.
            Rectangle { visible: win.split; Layout.fillHeight: true; implicitWidth: 1; color: Qt.alpha(theme.foreground, 0.12) }
            Item {
                id: splitHost
                visible: win.split
                Layout.fillWidth: true
                Layout.fillHeight: true
            }
        }

        Loader {
            id: chooserBar
            anchors.fill: parent
            active: !!chooser
            source: "ChooserBar.qml"
        }
        Binding {
            target: chooserBar.item
            property: "pane"
            value: win.activePane
            when: chooserBar.item
        }

        Loader {
            id: help
            anchors.fill: parent
            active: win.helpVisible
            visible: active
            source: "HelpOverlay.qml"
            onLoaded: item.forceActiveFocus()
        }
        Connections {
            target: help.item
            function onDismissed() { win.helpVisible = false }
        }
    }
}
