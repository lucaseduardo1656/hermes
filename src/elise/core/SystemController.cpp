#include "SystemController.h"

#include <QVariantMap>

namespace {
struct Accent { const char *key; const char *label; const char *base; const char *dim; };

// Accent presets. "orange" is the default since the Vexto rebrand
// (docs/elise/design-reference-vexto.md): #F39444 is the reference's own
// accent, #E04B0F its deeper tone.
static const Accent kAccents[] = {
    { "orange", "Laranja",      "#F39444", "#E04B0F" },
    { "gold",  "Areia",         "#D9C7A0", "#AE9F80" },
    { "teal",  "Teal",          "#3DB0A8", "#2C7E78" },
    { "blue",  "Azul cobalto",  "#3E7BFA", "#2A55B0" },
    { "red",   "Vermelho",      "#E5484D", "#A53236" },
};

namespace {
struct Design { const char *key; const char *label; };
// "elise" replaced the Material 3 look in the rebrand: neutral surfaces,
// light type, the accent spent only on signal. "nothing" stays as the
// squared, monospace alternative.
constexpr Design kDesigns[] = {
    { "elise",   "Elise"   },
    { "nothing", "Nothing" },
};
constexpr const char *kDefaultDesign = "elise";
}

constexpr const char *kDefaultAccent = "orange";

// Bumped when a release changes a default that saved settings would
// otherwise hide. 2 = the rebrand: orange accent, Elise design, dark only.
constexpr int kThemeVersion = 2;
}

SystemController::SystemController(QObject *parent)
    : QObject(parent)
    , m_settings(QStringLiteral("hermes"), QStringLiteral("elise"))
{
    // A unit that already saved "teal" and "m3" would never show the rebrand,
    // so the new defaults are applied once, then the user's choices stick.
    if (m_settings.value(QStringLiteral("themeVersion"), 0).toInt() < kThemeVersion) {
        m_settings.setValue(QStringLiteral("accent"), QString::fromLatin1(kDefaultAccent));
        m_settings.setValue(QStringLiteral("design"), QString::fromLatin1(kDefaultDesign));
        m_settings.setValue(QStringLiteral("themeVersion"), kThemeVersion);
        m_settings.sync();
    }
    // Dark only for now: the light palette predates the rebrand and was not
    // redesigned, so a saved "light" is ignored rather than shown half-done.
    m_dark = true;
    m_designKey = m_settings.value(QStringLiteral("design"),
                                  QString::fromLatin1(kDefaultDesign)).toString();
    {
        bool ok = false;
        for (const auto &d : kDesigns)
            if (m_designKey == QLatin1String(d.key)) { ok = true; break; }
        if (!ok) m_designKey = QString::fromLatin1(kDefaultDesign);
    }
    m_accentKey = m_settings.value(QStringLiteral("accent"),
                                   QString::fromLatin1(kDefaultAccent)).toString();
    bool ok = false;
    for (const auto &a : kAccents)
        if (m_accentKey == QLatin1String(a.key)) { ok = true; break; }
    if (!ok) m_accentKey = QString::fromLatin1(kDefaultAccent);
}

void SystemController::setDark(bool dark)
{
    // See the constructor: light returns with its own redesign.
    dark = true;
    if (m_dark == dark) return;
    m_dark = dark;
    m_settings.setValue(QStringLiteral("darkTheme"), dark);
    m_settings.sync();
    emit themeChanged();
}

void SystemController::setDesignKey(const QString &k)
{
    if (k == m_designKey) return;
    for (const auto &d : kDesigns) {
        if (k == QLatin1String(d.key)) {
            m_designKey = k;
            m_settings.setValue(QStringLiteral("design"), k);
            m_settings.sync();
            emit themeChanged();
            return;
        }
    }
}

QVariantList SystemController::designOptions() const
{
    QVariantList out;
    for (const auto &d : kDesigns) {
        QVariantMap m;
        m[QStringLiteral("key")]   = QString::fromLatin1(d.key);
        m[QStringLiteral("label")] = QString::fromUtf8(d.label);
        out.append(m);
    }
    return out;
}

void SystemController::setAccentKey(const QString &k)
{
    if (k == m_accentKey) return;
    for (const auto &a : kAccents) {
        if (k == QLatin1String(a.key)) {
            m_accentKey = k;
            m_settings.setValue(QStringLiteral("accent"), k);
            m_settings.sync();
            emit themeChanged();
            return;
        }
    }
}

QVariantList SystemController::accentOptions() const
{
    QVariantList out;
    for (const auto &a : kAccents) {
        QVariantMap m;
        m.insert(QStringLiteral("key"),   QString::fromLatin1(a.key));
        m.insert(QStringLiteral("label"), QString::fromLatin1(a.label));
        m.insert(QStringLiteral("color"), QString::fromLatin1(a.base));
        // The pressed tone each preset picks by hand; Colours exposes it as
        // palette.primaryPressed.
        m.insert(QStringLiteral("dim"),   QString::fromLatin1(a.dim));
        out.append(m);
    }
    return out;
}
