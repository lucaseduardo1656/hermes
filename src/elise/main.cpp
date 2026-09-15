#include <QGuiApplication>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QCursor>
#include <QStyleHints>
#include <QVariantMap>

#include "core/SystemController.h"
#include "core/PlayerController.h"
#include "core/NavigationController.h"
#include "core/settings/SettingsController.h"
#include "core/settings/AudioController.h"
#include "core/GpsController.h"
#include "core/CompassController.h"
#include "core/RoadInfoController.h"
#include "core/SpeechController.h"
#include "core/WeatherController.h"

int main(int argc, char *argv[])
{
    QGuiApplication app(argc, argv);

    // Desktop dev loop: ELISE_DEV_QML points at a directory holding an `Elise/`
    // module whose qmldir has had its `prefer :/qt/qml/Elise/` line stripped and
    // whose ui/ is a symlink into the source tree. Unset on the device, where
    // everything comes from the compiled-in resource as before.
    const QString devQml = qEnvironmentVariable("ELISE_DEV_QML");
    const bool devMode = !devQml.isEmpty();

    // The headunit has no pointer — on a desktop the cursor has to stay visible
    // or the window is unusable.
    if (!devMode)
        app.setOverrideCursor(Qt::BlankCursor);

    // The resistive WaveShare panel jitters several pixels the instant a finger
    // lands, which made the map's pan DragHandler grab the touch immediately and
    // starve the long-press detection. Raise the drag threshold so a small
    // jitter no longer counts as a drag — pan still feels responsive.
    app.styleHints()->setStartDragDistance(28);

    SystemController    system;
    PlayerController    player;
    NavigationController nav;
    SettingsController   settings;
    GpsController        gps;
    CompassController    compass;
    RoadInfoController   roadInfo;
    roadInfo.attachGps(&gps);
    WeatherController    weather;
    weather.bindGps(&gps);
    SpeechController     speech;

    QQmlApplicationEngine engine;
    engine.rootContext()->setContextProperty("System",   &system);
    engine.rootContext()->setContextProperty("Player",   &player);
    engine.rootContext()->setContextProperty("Nav",      &nav);
    engine.rootContext()->setContextProperty("Settings", &settings);
    engine.rootContext()->setContextProperty("GPS",      &gps);
    engine.rootContext()->setContextProperty("Compass",  &compass);
    engine.rootContext()->setContextProperty("RoadInfo", &roadInfo);
    engine.rootContext()->setContextProperty("Weather",  &weather);
    engine.rootContext()->setContextProperty("Speech",   &speech);

    // Locations the QML needs that are fixed absolute paths on the image but
    // cannot be on a desktop: /usr/share/fonts is not writable by a dev build
    // and /var/cache is not creatable unprivileged. Defaults are the device
    // paths, so nothing changes there.
    QVariantMap paths;
    paths["fonts"]    = qEnvironmentVariable("ELISE_FONTS_DIR", "/usr/share/fonts");
    paths["mapCache"] = qEnvironmentVariable("ELISE_MAP_CACHE_DIR", "/var/cache/elise-maplibre");
    engine.rootContext()->setContextProperty("Paths", paths);

    // Live EQ: when user changes preset, apply the af filter to mpv immediately.
    QObject::connect(settings.audio(), &AudioController::eqPresetChanged,
                     [&player, &settings]() {
                         player.setAudioFilter(settings.audio()->eqFilterString());
                     });

    // Must come before loadFromModule. QQmlTypeLoader's constructor registers
    // qrc:/qt/qml *after* the env-var paths and every add prepends, so the
    // resource module outranks QML_IMPORT_PATH; an explicit addImportPath here
    // prepends again and so lands ahead of it.
    if (devMode)
        engine.addImportPath(devQml);

    engine.loadFromModule("Elise", "Main");

    if (engine.rootObjects().isEmpty())
        return 1;

    return app.exec();
}
