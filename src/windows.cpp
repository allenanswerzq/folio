#include "windows.h"

#include <QQmlContext>
#include <QQmlEngine>
#include <QQuickWindow>

#include "backend.h"
#include "fileops.h"
#include "foreignparent.h"
#include "glyphprovider.h"
#ifdef __GLIBC__
#include <malloc.h>
#endif

static void initQmlCache() {
    Q_INIT_RESOURCE(qmlcache_folio_core);
}

Windows::Windows(QQmlEngine *engine, Plugins *plugins, Places *places, QObject *parent)
    : QObject(parent), m_engine(engine), m_plugins(plugins), m_places(places),
      m_component((initQmlCache(), engine), QUrl("qrc:/FolioUI/Main.qml")),
      m_pane(engine, QUrl("qrc:/FolioUI/FolderPane.qml")) {
    if (m_engine && !m_engine->imageProvider("glyph"))
        m_engine->addImageProvider("glyph", new GlyphProvider);
    // Main.qml calls windows.openSplit() and windows.closeSplit().
    engine->rootContext()->setContextProperty("windows", this);
    // Only a file chooser's windows have one.
    engine->rootContext()->setContextProperty("chooser", static_cast<QObject *>(nullptr));
    m_reclaim.setSingleShot(true);
    m_reclaim.setInterval(400);
    connect(&m_reclaim, &QTimer::timeout, this, [this] {
        if (m_engine)
            m_engine->collectGarbage();
#ifdef __GLIBC__
        malloc_trim(0);
#endif
    });
}

void Windows::scheduleReclaim() {
    m_reclaim.start();
}

Windows::Pane Windows::makePane(QQmlComponent &component, QQmlContext *parent, QObject *chooser) {
    // A context per pane overrides `backend` and `fileOps`; everything else
    // comes from the contexts above it, shared.
    Pane pane;
    pane.context = new QQmlContext(parent, this);
    pane.backend = new Backend({}, this);
    pane.backend->setPlugins(m_plugins);
    if (m_places)
        pane.backend->setPlaces(m_places);
    pane.fileOps = new FileOps(this);
    pane.context->setContextProperty("backend", pane.backend);
    pane.context->setContextProperty("fileOps", pane.fileOps);
    if (chooser) {
        pane.context->setContextProperty("chooser", chooser);
        pane.backend->setChoosing(true);
    }
    pane.item = component.create(pane.context);
    if (!pane.item) {
        qWarning().noquote() << component.errorString();
        release(pane);
        return {};
    }
    connect(pane.backend, &Backend::newWindowRequested, this, [this](const QString &path) { open(path); });
    return pane;
}

Backend *Windows::open(const QString &folder, const QString &select, QObject *chooser, const QString &parentWindow) {
    Pane main = makePane(m_component, m_engine->rootContext(), chooser);
    auto *window = qobject_cast<QQuickWindow *>(main.item);
    if (!window) {
        release(main);
        return nullptr;
    }
    if (!parentWindow.isEmpty())
        ForeignParent::attach(window, parentWindow);
    m_windows.prepend({main, {}, {}});

    // Whichever window was used last answers "Show in folder".
    connect(window, &QQuickWindow::activeChanged, this, [this, window] {
        if (!window->isActive())
            return;
        for (int i = 0; i < m_windows.size(); ++i)
            if (m_windows[i].main.item == window)
                m_windows.move(i, 0);
    });
    connect(window, &QQuickWindow::closing, this, [this, window] { close(window); });

    if (select.isEmpty())
        main.backend->navigate(folder);
    else
        main.backend->showItem(folder + "/" + select);
    return main.backend;
}

Backend *Windows::latest() const {
    if (m_windows.isEmpty())
        return nullptr;
    const Window &w = m_windows.first();
    if (w.main.item) {
        if (QObject *active = w.main.item->property("activePane").value<QObject *>()) {
            if (auto *backend = active->property("paneBackend").value<Backend *>())
                return backend;
        }
    }
    return w.main.backend;
}

void Windows::close(QObject *window) {
    for (int i = 0; i < m_windows.size(); ++i) {
        if (m_windows[i].main.item != window)
            continue;
        Window w = m_windows.takeAt(i);
        // Extra panes (split and tabs) go before the window holding them.
        // Releasing a backend also closes its preview, if one is open.
        release(w.split);
        for (Pane &tab : w.tabs)
            release(tab);
        release(w.main);
        scheduleReclaim();
        return;
    }
}

Windows::Window *Windows::find(QObject *window) {
    for (Window &w : m_windows)
        if (w.main.item == window)
            return &w;
    return nullptr;
}

QObject *Windows::openSplit(QObject *window, const QString &folder) {
    Window *w = find(window);
    if (!w)
        return nullptr;
    if (!w->split.item) {
        // Inside the window's context, with its own backend and file work.
        w->split = makePane(m_pane, w->main.context);
        if (!w->split.item)
            return nullptr;
        w->split.backend->setChoosing(w->main.backend->choosing());
        // Owned here, not by QML's garbage collector, though QML holds it.
        QQmlEngine::setObjectOwnership(w->split.item, QQmlEngine::CppOwnership);
        w->split.backend->navigate(folder);
    }
    return w->split.item;
}

void Windows::closeSplit(QObject *window) {
    if (Window *w = find(window)) {
        release(w->split);
        scheduleReclaim();
    }
}

QObject *Windows::openTab(QObject *window, const QString &folder) {
    Window *w = find(window);
    if (!w)
        return nullptr;
    Pane tab = makePane(m_pane, w->main.context);
    if (!tab.item)
        return nullptr;
    tab.backend->setChoosing(w->main.backend->choosing());
    QQmlEngine::setObjectOwnership(tab.item, QQmlEngine::CppOwnership);
    tab.backend->navigate(folder);
    w->tabs.append(tab);
    return tab.item;
}

void Windows::closeTab(QObject *window, QObject *pane) {
    Window *w = find(window);
    if (!w || !pane)
        return;
    for (int i = 0; i < w->tabs.size(); ++i) {
        if (w->tabs[i].item != pane)
            continue;
        Pane tab = w->tabs.takeAt(i);
        release(tab);
        scheduleReclaim();
        return;
    }
}

void Windows::release(Pane &pane) {
    // The pane goes first, then what its QML was bound to. Its file work
    // goes once it's done, so what that changes can still be undone.
    if (pane.item)
        pane.item->deleteLater();
    if (pane.backend)
        pane.backend->deleteLater();
    if (pane.fileOps)
        pane.fileOps->deleteWhenDone();
    if (pane.context)
        pane.context->deleteLater();
    pane = {};
}
