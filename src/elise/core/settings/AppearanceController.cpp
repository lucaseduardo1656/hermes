#include "AppearanceController.h"

#include <QVariantMap>

namespace {
// Local vector styles (3D buildings, no basemap POIs — only ours show), built
// by tools/roaddata/make_map_styles.py and shipped in the board overlay.
// "map-elise" is the rebrand's default: dark land with shaded relief. Light and
// dark are the flat Tesla-like maps it replaced, kept as choices.
// Styles ship in the board rootfs overlay. ELISE_STYLES_DIR repoints them for a
// desktop run, where that absolute path does not exist — same escape hatch as
// ELISE_FONTS_DIR.
static QString stylesDir()
{
    const QString env = qEnvironmentVariable("ELISE_STYLES_DIR");
    if (env.isEmpty())
        return QStringLiteral("file:///usr/share/hermes/styles/");
    return QStringLiteral("file://") + env + (env.endsWith(QLatin1Char('/')) ? "" : "/");
}
constexpr const char *kDefault  = "map-elise";
// Bumped when a release changes the default map; see the constructor.
constexpr int kMapStyleVersion = 2;

struct StyleDef { const char *key; const char *label; };
static const StyleDef kStyles[] = {
    { "map-elise", "Elise (relevo)" },
    { "map-dark",  "Escuro (3D)" },
    { "map-light", "Claro (3D)" },
};
}

AppearanceController::AppearanceController(QObject *parent)
    : QObject(parent)
    , m_settings(QStringLiteral("hermes"), QStringLiteral("elise"))
{
    // A saved "map-light" would hide the rebrand's map, so the new default is
    // applied once; after that the user's choice sticks.
    if (m_settings.value(QStringLiteral("mapStyleVersion"), 0).toInt() < kMapStyleVersion) {
        m_settings.setValue(QStringLiteral("mapStyle"), QString::fromLatin1(kDefault));
        m_settings.setValue(QStringLiteral("mapStyleVersion"), kMapStyleVersion);
        m_settings.sync();
    }
    m_mapStyle = m_settings.value(QStringLiteral("mapStyle"),
                                  QString::fromLatin1(kDefault)).toString();
    // Sanitise: if the persisted value isn't a known key, fall back.
    bool valid = false;
    for (const auto &s : kStyles)
        if (m_mapStyle == QLatin1String(s.key)) { valid = true; break; }
    if (!valid) m_mapStyle = QString::fromLatin1(kDefault);

    m_units      = m_settings.value(QStringLiteral("units"), m_units).toString();
    if (m_units != QStringLiteral("metric") && m_units != QStringLiteral("imperial"))
        m_units = QStringLiteral("metric");
    m_timeFormat = m_settings.value(QStringLiteral("timeFormat"), m_timeFormat).toString();
    if (m_timeFormat != QStringLiteral("24h") && m_timeFormat != QStringLiteral("12h"))
        m_timeFormat = QStringLiteral("24h");
    m_animationsEnabled = m_settings.value(QStringLiteral("animations"), true).toBool();
    m_textScale = qBound(0.9, m_settings.value(QStringLiteral("textScale"), 1.0).toDouble(), 1.3);
}

void AppearanceController::setUnits(const QString &u) {
    if (u == m_units) return;
    if (u != QStringLiteral("metric") && u != QStringLiteral("imperial")) return;
    m_units = u;
    m_settings.setValue(QStringLiteral("units"), u);
    m_settings.sync();
    emit unitsChanged();
}

void AppearanceController::setTimeFormat(const QString &f) {
    if (f == m_timeFormat) return;
    if (f != QStringLiteral("24h") && f != QStringLiteral("12h")) return;
    m_timeFormat = f;
    m_settings.setValue(QStringLiteral("timeFormat"), f);
    m_settings.sync();
    emit timeFormatChanged();
}

void AppearanceController::setAnimationsEnabled(bool on) {
    if (on == m_animationsEnabled) return;
    m_animationsEnabled = on;
    m_settings.setValue(QStringLiteral("animations"), on);
    m_settings.sync();
    emit animationsEnabledChanged();
}

void AppearanceController::setTextScale(double s) {
    s = qBound(0.9, s, 1.3);
    if (qFuzzyCompare(s, m_textScale)) return;
    m_textScale = s;
    m_settings.setValue(QStringLiteral("textScale"), s);
    m_settings.sync();
    emit textScaleChanged();
}

QString AppearanceController::mapStyleUrl() const {
    return stylesDir() + m_mapStyle + QStringLiteral(".json");
}

QVariantList AppearanceController::mapStyleOptions() const {
    QVariantList out;
    for (const auto &s : kStyles) {
        QVariantMap m;
        m.insert(QStringLiteral("key"),   QString::fromLatin1(s.key));
        m.insert(QStringLiteral("label"), QString::fromLatin1(s.label));
        out.append(m);
    }
    return out;
}

void AppearanceController::setMapStyle(const QString &key) {
    if (key == m_mapStyle) return;
    bool valid = false;
    for (const auto &s : kStyles)
        if (key == QLatin1String(s.key)) { valid = true; break; }
    if (!valid) return;
    m_mapStyle = key;
    m_settings.setValue(QStringLiteral("mapStyle"), key);
    m_settings.sync();
    emit mapStyleChanged();
}
