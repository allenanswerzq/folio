// folio — Omarchy's file manager: airy, keyboard-first, and following the theme.

#include <QDir>
#include <QFileInfo>
#include <QGuiApplication>
#include <QIcon>
#include <QPixmapCache>
#include <QQmlApplicationEngine>
#include <QQmlEngine>
#include <QQmlContext>
#include <QUrl>
#include <cstdio>
#include <memory>
#ifdef __GLIBC__
#include <malloc.h>
#endif

#include "chooser.h"
#include "dragpicture.h"
#include "filemanager1.h"
#include "foldermodel.h"
#include "glyphprovider.h"
#include "kineticscroll.h"
#include "places.h"
#include "plugins.h"
#include "previewer.h"
#include "theme.h"
#include "thumbnails.h"
#include "translator.h"
#include "windows.h"

// Accepts a path, a file:// URI (how launchers and xdg-open pass folders),
// or nothing for home. A file opens its folder with the file selected.
static QString startPath(const QStringList &args, QString *select) {
    if (args.size() < 2)
        return QDir::homePath();
    const QString arg = args.at(1);
    const QUrl url(arg);
    const QString path = url.isLocalFile() ? url.toLocalFile() : QFileInfo(arg).absoluteFilePath();
    const QFileInfo info(path);
    if (info.isDir())
        return info.absoluteFilePath();
    if (info.exists()) {
        *select = info.fileName();
        return info.absolutePath();
    }
    return QDir::homePath();
}

static void setUp(QGuiApplication &app) {
    app.setApplicationName("folio");
    // Settings (the chosen view) go to ~/.config/folio/folio.conf.
    app.setOrganizationName("folio");
    // On Wayland the compositor gets the app icon from desktopFileName (.desktop);
    // loading the scalable SVG window icon pulls in libqsvg + libQt6Svg (~650 KB PSS).
    if (!app.platformName().startsWith(QLatin1String("wayland")))
        app.setWindowIcon(QIcon::fromTheme("folio"));
    // Cap Qt's global pixmap cache (default 10 MB) since Folio caches thumbnails on disk.
    QPixmapCache::setCacheLimit(2048);
    // Creatable too: the column view lists each folder on the way here.
    qmlRegisterType<FolderModel>("Folio", 1, 0, "FolderModel");
    qmlRegisterType<DragPicture>("Folio", 1, 0, "DragPicture");
    qmlRegisterType<KineticScroll>("Folio", 1, 0, "KineticScroll");
}

// `folio preview [--hidden] [--sort name|kind|modified|oldest|size] [--follow] FILE`:
// the large look at one file, stepping through its folder. Its own process,
// so a file that crashes a decoder only closes this window.
static int preview(QGuiApplication &app) {
    // Qt's FFmpeg backend first tries every kind of video hardware it knows
    // (VDPAU, CUDA, VA-API, Vulkan), which takes seconds before the first
    // frame. A preview is a quick look, so it decodes in software and starts
    // at once, unless the user picked the hardware themselves. Set before
    // the multimedia plugin loads, when the window does.
    for (const char *name : {"QT_FFMPEG_DECODING_HW_DEVICE_TYPES", "QT_FFMPEG_ENCODING_HW_DEVICE_TYPES"})
        if (!qEnvironmentVariableIsSet(name))
            qputenv(name, "none");
    QStringList args = app.arguments().mid(2);
    bool showHidden = false;
    bool follow = false;
    QString sort = "name";
    QString path;
    while (!args.isEmpty()) {
        const QString arg = args.takeFirst();
        if (arg == "--hidden")
            showHidden = true;
        else if (arg == "--follow")
            follow = true;
        else if (arg == "--sort" && !args.isEmpty())
            sort = args.takeFirst();
        else
            path = QUrl(arg).isLocalFile() ? QUrl(arg).toLocalFile() : arg;
    }
    if (path.isEmpty() || !QFileInfo::exists(path)) {
        fprintf(stderr, "usage: folio preview [--hidden] [--sort name|kind|modified|oldest|size] [--follow] FILE\n");
        return 1;
    }

    // Its own app id, so window rules can float it the way Omarchy floats
    // Sushi's previewer.
    app.setDesktopFileName("folio-preview");

    Translator translator;
    app.installTranslator(&translator);
    Theme theme;
    // The system's fixed-width font (Omarchy's pick) and its size, followed
    // live: Folio's own font.
    theme.followSystemFont();
    Thumbnails thumbnails;
    Previewer previewer;
    previewer.start(path, showHidden, sort);
    if (follow)
        previewer.connectToFolio();

    QQmlApplicationEngine engine;
    QObject::connect(&translator, &Translator::changed, &engine, &QQmlEngine::retranslate);
    QObject::connect(&translator, &Translator::changed, &previewer, &Previewer::relist);
    engine.addImageProvider("thumb", new ThumbnailProvider(&thumbnails));
    engine.addImageProvider("glyph", new GlyphProvider);
    engine.rootContext()->setContextProperty("translator", &translator);
    engine.rootContext()->setContextProperty("theme", &theme);
    engine.rootContext()->setContextProperty("previewer", &previewer);
    engine.load(QUrl("qrc:/FolioUI/PreviewWindow.qml"));
    if (engine.rootObjects().isEmpty())
        return 1;
    return app.exec();
}

// Folio's shared UI and backend state, built lazily by `folio chooser` on
// its first dialog so D-Bus activation at login stays fast.
struct Session {
    Translator translator;
    Theme theme;
    Places places;
    Thumbnails thumbnails;
    Plugins plugins;
    QQmlEngine engine;
    Windows windows;

    explicit Session(bool chooser) : plugins(translator.language()), windows(&engine, &plugins, &places) {
        // Installed before anything is translated, and every qsTr() binding is
        // re-evaluated when the Omarchy language changes.
        QCoreApplication::installTranslator(&translator);
        theme.setPortalTextScaleEnabled(!chooser);
        theme.followSystemFont();
        // Plugins' text follows the language too.
        QObject::connect(&translator, &Translator::changed, &plugins, [this] { plugins.setLanguage(translator.language()); });
        QObject::connect(&translator, &Translator::changed, &engine, &QQmlEngine::retranslate);
        engine.addImageProvider("thumb", new ThumbnailProvider(&thumbnails));
        engine.addImageProvider("plugin-icon", new PluginIconProvider);
        engine.rootContext()->setContextProperty("translator", &translator);
        engine.rootContext()->setContextProperty("theme", &theme);
        engine.rootContext()->setContextProperty("places", &places);
        engine.rootContext()->setContextProperty("plugins", &plugins);
    }
};

int main(int argc, char *argv[]) {
#ifdef __GLIBC__
    // Limit non-main malloc arenas and lower mmap/trim thresholds so transient
    // worker allocations and closed tabs return pages to the OS promptly.
    mallopt(M_ARENA_MAX, 2);
    mallopt(M_MMAP_THRESHOLD, 131072);
    mallopt(M_TRIM_THRESHOLD, 131072);
#endif
    const bool chooser = argc > 1 && qstrcmp(argv[1], "chooser") == 0;
    // Folio draws its own themed look and reads Omarchy's fontconfig, shell.toml
    // and portal text scale directly; skip loading qtengine / portal platform themes
    // (~2 MB PSS saved, and chooser never blocks on xdg-desktop-portal startup).
    if (!qEnvironmentVariableIsSet("FOLIO_KEEP_PLATFORMTHEME"))
        qputenv("QT_QPA_PLATFORMTHEME", "generic");
    // On Wayland, prefer Qt's built-in text-input-v3 client over the legacy fcitx5
    // Qt plugin, which pulls in libQt6Widgets (~3.0 MB PSS). fcitx5 handles native
    // Wayland text-input-v3 directly on compositors like Hyprland.
    if (!qEnvironmentVariableIsSet("FOLIO_KEEP_IM_MODULE")
        && qEnvironmentVariableIsSet("WAYLAND_DISPLAY")
        && qEnvironmentVariable("QT_IM_MODULE").startsWith(QLatin1String("fcitx")))
        qputenv("QT_IM_MODULE", "wayland");
    // Software Qt Quick avoids loading Mesa Gallium + LLVM (~35-42 MB PSS) and
    // starts ~30% faster while remaining pixel-identical. Respect explicit overrides.
    if (!qEnvironmentVariableIsSet("QT_QUICK_BACKEND")
        && !qEnvironmentVariableIsSet("QSG_RHI_BACKEND")
        && qEnvironmentVariable("QT_QPA_PLATFORM") != QLatin1String("offscreen"))
        qputenv("QT_QUICK_BACKEND", "software");
    QGuiApplication app(argc, argv);
    setUp(app);
    if (app.arguments().value(1) == "preview")
        return preview(app);

    // Matches the window to folio.desktop, so the compositor (Wayland app_id)
    // and the launcher pick up the installed icon. A chooser's windows have
    // their own, so a window rule can float them.
    app.setDesktopFileName(chooser ? "folio-chooser" : "folio");

    std::unique_ptr<Session> session;
    const auto ensureSession = [&]() -> Windows * {
        if (!session)
            session = std::make_unique<Session>(chooser);
        return &session->windows;
    };

    if (chooser) {
        // Its windows come and go with its dialogs; it quits a minute after
        // the last one instead (see Chooser).
        app.setQuitOnLastWindowClosed(false);
        QObject portal;
        if (!Chooser::registerOn(&portal, ensureSession))
            return 1;
        return app.exec();
    }

    Windows *windows = ensureSession();
    QString select;
    const QString start = startPath(app.arguments(), &select);
    if (!windows->open(start, select))
        return 1;
    FileManager1::registerOn(windows);

    return app.exec();
}
