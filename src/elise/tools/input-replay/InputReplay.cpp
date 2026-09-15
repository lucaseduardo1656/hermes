// Scripted input for the desktop dev loop.
//
// A Qt generic plugin, loaded into an unmodified elise:
//
//   QT_PLUGIN_PATH=<build>/plugins QT_QPA_GENERIC_PLUGINS=elise-replay:<script.json>
//
// (`scripts/dev.sh --replay=<script.json>` sets both). It drives the window
// through QWindowSystemInterface — the same queue a compositor's input arrives
// on — so exclusive and passive grabs, Flickable press-stealing and TapHandler
// policies behave as they do under a finger. Touch by default, mouse on request.
//
// It exists to reproduce input bugs without the panel, a finger or the Pi.
// Why not uinput or wtype: /dev/uinput is root-only on the dev machine, niri
// has no input injection, and a plugin needs no change to elise at all.
//
// A script is a JSON array of steps, run in order:
//   {"wait": ms}
//   {"log": "text"}                        marker in the log, to line up with grab traces
//   {"tap": T, "hold": ms, "jitter": px}   press, optional wobble, release
//   {"press": T} {"move": T} {"release": {}}
//   {"drag": {"from": T, "to": T | "by": [dx, dy], "ms": 350, "steps": 14}}
//   {"expect": {...item, "prop": "p", "equals": v}}   PASS/FAIL line, counted
//   {"print": {...item, "prop": "p"}}  {"geometry": item}
//   {"grab": "/path.png"}  {"quit": true}
// Any step takes "via": "touch" | "mouse". A target T is [x, y] in window
// coordinates, or an item: {"item": "TypeName", "where": {"prop": value},
// "index": n, "at": [fx, fy]} — the nth visible item of that QML type whose
// properties match, at a fractional point inside it (default the centre). A
// target clipped out of view is an error rather than a tap on whatever is there.

#include <QCoreApplication>
#include <QFile>
#include <QGenericPlugin>
#include <QGuiApplication>
#include <QImage>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QPointer>
#include <QPointingDevice>
#include <QQuickItem>
#include <QQuickWindow>
#include <QScreen>
#include <QTimer>
#include <qpa/qwindowsysteminterface.h>

#include <algorithm>
#include <cstdio>
#include <deque>
#include <optional>

namespace {

void say(const QString &s)
{
    std::fprintf(stderr, "REPLAY %s\n", qPrintable(s));
    std::fflush(stderr);
}

bool typeMatches(const QObject *o, const QString &type)
{
    const QString cls = QString::fromLatin1(o->metaObject()->className());
    // QML types carry a generated suffix; built-in items are QQuick-prefixed
    // C++ classes, so "Text" has to find QQuickText.
    return cls == type || cls == QLatin1String("QQuick") + type
        || cls.startsWith(type + QLatin1String("_QMLTYPE_")) || cls.startsWith(type + QLatin1String("_QML_"));
}

QJsonArray point(QPointF p) { return QJsonArray{p.x(), p.y()}; }

} // namespace

class InputReplay : public QObject
{
    Q_OBJECT
public:
    explicit InputReplay(const QString &path)
    {
        QFile f(path);
        if (!f.open(QIODevice::ReadOnly)) {
            say("cannot open script " + path);
            return;
        }
        QJsonParseError err;
        const QJsonDocument doc = QJsonDocument::fromJson(f.readAll(), &err);
        if (!doc.isArray()) {
            say("script must be a JSON array: " + err.errorString());
            return;
        }
        m_steps = doc.array();
        m_touch = new QPointingDevice(QStringLiteral("elise-replay-touch"), 0x7e91a,
                                      QInputDevice::DeviceType::TouchScreen, QPointingDevice::PointerType::Finger,
                                      QInputDevice::Capability::Position | QInputDevice::Capability::Area
                                          | QInputDevice::Capability::Pressure,
                                      10, 0, QString(), QPointingDeviceUniqueId(), this);
        QWindowSystemInterface::registerInputDevice(m_touch);
        QTimer::singleShot(100, this, &InputReplay::waitForWindow);
    }

private:
    void waitForWindow()
    {
        const auto windows = QGuiApplication::topLevelWindows();
        for (QWindow *w : windows) {
            auto *qw = qobject_cast<QQuickWindow *>(w);
            if (qw && qw->isExposed()) {
                m_window = qw;
                say(QStringLiteral("window %1x%2, %3 steps").arg(qw->width()).arg(qw->height()).arg(m_steps.size()));
                next();
                return;
            }
        }
        QTimer::singleShot(100, this, &InputReplay::waitForWindow);
    }

    void schedule(int ms) { QTimer::singleShot(std::max(0, ms), this, &InputReplay::next); }

    void collect(QQuickItem *it, const QString &type, const QJsonObject &where, QList<QQuickItem *> &hits) const
    {
        if (!it->isVisible())
            return;
        if (typeMatches(it, type)) {
            bool ok = true;
            for (auto i = where.begin(); i != where.end() && ok; ++i) {
                const QVariant v = it->property(i.key().toUtf8().constData());
                ok = v.isValid() && v.toString() == i.value().toVariant().toString();
            }
            if (ok)
                hits << it;
        }
        const auto children = it->childItems();
        for (QQuickItem *c : children)
            collect(c, type, where, hits);
    }

    QQuickItem *findItem(const QJsonObject &o, QString *why) const
    {
        QList<QQuickItem *> hits;
        collect(m_window->contentItem(), o.value("item").toString(), o.value("where").toObject(), hits);
        const int index = o.value("index").toInt(0);
        if (hits.size() <= index) {
            *why = QStringLiteral("no visible %1 matching %2 (found %3)")
                       .arg(o.value("item").toString(),
                            QString::fromUtf8(QJsonDocument(o.value("where").toObject()).toJson(QJsonDocument::Compact)))
                       .arg(hits.size());
            return nullptr;
        }
        return hits[index];
    }

    std::optional<QPointF> resolve(const QJsonValue &v, QString *why) const
    {
        if (v.isArray()) {
            const QJsonArray a = v.toArray();
            return QPointF(a[0].toDouble(), a[1].toDouble());
        }
        const QJsonObject o = v.toObject();
        QQuickItem *item = findItem(o, why);
        if (!item)
            return std::nullopt;
        const QRectF r = item->mapRectToScene(QRectF(0, 0, item->width(), item->height()));
        QPointF at(0.5, 0.5);
        if (o.contains("at")) {
            const QJsonArray a = o.value("at").toArray();
            at = QPointF(a[0].toDouble(), a[1].toDouble());
        }
        const QPointF p(r.x() + r.width() * at.x(), r.y() + r.height() * at.y());
        QRectF visible(0, 0, m_window->width(), m_window->height());
        for (QQuickItem *a = item->parentItem(); a; a = a->parentItem())
            if (a->clip())
                visible &= a->mapRectToScene(QRectF(0, 0, a->width(), a->height()));
        if (!visible.contains(p)) {
            *why = QStringLiteral("target at (%1, %2) is clipped out of view").arg(p.x()).arg(p.y());
            return std::nullopt;
        }
        return p;
    }

    void touch(QEventPoint::State state, QPointF local)
    {
        QWindowSystemInterface::TouchPoint tp;
        tp.id = 1;
        const QPointF global = m_window->mapToGlobal(local);
        tp.area = QRectF(global - QPointF(3, 3), QSizeF(6, 6));
        const QRectF screen = m_window->screen()->geometry();
        tp.normalPosition = QPointF(global.x() / screen.width(), global.y() / screen.height());
        tp.pressure = state == QEventPoint::State::Released ? 0 : 1;
        tp.state = state;
        QWindowSystemInterface::handleTouchEvent(m_window, m_touch, QList<QWindowSystemInterface::TouchPoint>{tp});
    }

    void mouse(QEvent::Type type, QPointF local)
    {
        const Qt::MouseButton button = type == QEvent::MouseMove ? Qt::NoButton : Qt::LeftButton;
        const Qt::MouseButtons held = type == QEvent::MouseButtonRelease ? Qt::NoButton : m_mouseButtons;
        QWindowSystemInterface::handleMouseEvent(m_window, local, m_window->mapToGlobal(local), held, button, type);
    }

    void fail(const QString &why)
    {
        ++m_failed;
        say("FAIL " + why);
    }

    void next()
    {
        if (!m_window) {
            say("window gone");
            return;
        }
        QJsonObject step;
        if (!m_pending.empty()) {
            step = m_pending.front();
            m_pending.pop_front();
        } else if (m_index < m_steps.size()) {
            step = m_steps[m_index++].toObject();
        } else {
            say(QStringLiteral("script done — %1 expectation(s), %2 failed").arg(m_expects).arg(m_failed));
            return;
        }
        const bool mouseVia = step.value("via").toString() == QLatin1String("mouse");
        QString why;

        if (step.contains("wait")) {
            schedule(step.value("wait").toInt());
        } else if (step.contains("log")) {
            say("--- " + step.value("log").toString());
            schedule(0);
        } else if (step.contains("_down") || step.contains("_move") || step.contains("_up")) {
            const QString k = step.contains("_down") ? "_down" : step.contains("_move") ? "_move" : "_up";
            const QJsonArray a = step.value(k).toArray();
            const QPointF p(a[0].toDouble(), a[1].toDouble());
            m_last = p;
            if (mouseVia) {
                if (k == "_down") m_mouseButtons = Qt::LeftButton;
                mouse(k == "_down" ? QEvent::MouseButtonPress : k == "_move" ? QEvent::MouseMove : QEvent::MouseButtonRelease, p);
                if (k == "_up") m_mouseButtons = Qt::NoButton;
            } else {
                touch(k == "_down" ? QEventPoint::State::Pressed
                      : k == "_move" ? QEventPoint::State::Updated : QEventPoint::State::Released, p);
            }
            schedule(0);
        } else if (step.contains("tap") || step.contains("press") || step.contains("move")) {
            const QString k = step.contains("tap") ? "tap" : step.contains("press") ? "press" : "move";
            const auto p = resolve(step.value(k), &why);
            if (!p) {
                fail(k + ": " + why);
                schedule(0);
                return;
            }
            const QString via = mouseVia ? "mouse" : "touch";
            if (k == "press") {
                m_pending.push_back({{"_down", point(*p)}, {"via", via}});
            } else if (k == "move") {
                m_pending.push_back({{"_move", point(*p)}, {"via", via}});
            } else {
                const int hold = step.value("hold").toInt(90);
                const double jitter = step.value("jitter").toDouble(0);
                const QPointF wobble = *p + QPointF(jitter, jitter * 0.6);
                m_pending.push_back({{"_down", point(*p)}, {"via", via}});
                m_pending.push_back({{"wait", hold / 2}});
                if (jitter != 0)
                    m_pending.push_back({{"_move", point(wobble)}, {"via", via}});
                m_pending.push_back({{"wait", hold - hold / 2}});
                m_pending.push_back({{"_up", point(jitter != 0 ? wobble : *p)}, {"via", via}});
            }
            schedule(0);
        } else if (step.contains("release")) {
            m_pending.push_back({{"_up", point(m_last)}, {"via", mouseVia ? "mouse" : "touch"}});
            schedule(0);
        } else if (step.contains("drag")) {
            const QJsonObject d = step.value("drag").toObject();
            const auto from = resolve(d.value("from"), &why);
            std::optional<QPointF> to;
            if (from && d.contains("by")) {
                const QJsonArray by = d.value("by").toArray();
                to = *from + QPointF(by[0].toDouble(), by[1].toDouble());
            } else if (from) {
                to = resolve(d.value("to"), &why);
            }
            if (!from || !to) {
                fail("drag: " + why);
                schedule(0);
                return;
            }
            const int steps = std::max(1, d.value("steps").toInt(14));
            const int ms = d.value("ms").toInt(350);
            const QString via = mouseVia ? "mouse" : "touch";
            m_pending.push_back({{"_down", point(*from)}, {"via", via}});
            for (int i = 1; i <= steps; ++i) {
                m_pending.push_back({{"wait", ms / steps}});
                m_pending.push_back({{"_move", point(*from + (*to - *from) * (double(i) / steps))}, {"via", via}});
            }
            m_pending.push_back({{"_up", point(*to)}, {"via", via}});
            schedule(0);
        } else if (step.contains("expect") || step.contains("print")) {
            const bool expect = step.contains("expect");
            const QJsonObject o = step.value(expect ? "expect" : "print").toObject();
            QQuickItem *item = findItem(o, &why);
            const QString prop = o.value("prop").toString();
            const QVariant v = item ? item->property(prop.toUtf8().constData()) : QVariant();
            if (!item) {
                fail((expect ? "expect: " : "print: ") + why);
                if (expect) ++m_expects;
            } else if (!expect) {
                say(QStringLiteral("%1.%2 = %3").arg(o.value("item").toString(), prop, v.toString()));
            } else {
                ++m_expects;
                const QString want = o.value("equals").toVariant().toString();
                if (v.toString() == want)
                    say(QStringLiteral("PASS %1.%2 == %3").arg(o.value("item").toString(), prop, want));
                else
                    fail(QStringLiteral("%1.%2 is %3, expected %4").arg(o.value("item").toString(), prop, v.toString(), want));
            }
            schedule(0);
        } else if (step.contains("geometry")) {
            QQuickItem *item = findItem(step.value("geometry").toObject(), &why);
            if (!item) {
                fail("geometry: " + why);
            } else {
                const QRectF r = item->mapRectToScene(QRectF(0, 0, item->width(), item->height()));
                say(QStringLiteral("geometry %1: x %2 y %3 w %4 h %5")
                        .arg(step.value("geometry").toObject().value("item").toString())
                        .arg(r.x()).arg(r.y()).arg(r.width()).arg(r.height()));
            }
            schedule(0);
        } else if (step.contains("grab")) {
            const QString path = step.value("grab").toString();
            say((m_window->grabWindow().save(path) ? "grabbed " : "FAILED to grab ") + path);
            schedule(0);
        } else if (step.contains("quit")) {
            say(QStringLiteral("quit — %1 expectation(s), %2 failed").arg(m_expects).arg(m_failed));
            QCoreApplication::exit(m_failed ? 1 : 0);
        } else {
            fail("unknown step " + QString::fromUtf8(QJsonDocument(step).toJson(QJsonDocument::Compact)));
            schedule(0);
        }
    }

    QJsonArray m_steps;
    qsizetype m_index = 0;
    std::deque<QJsonObject> m_pending;
    QPointer<QQuickWindow> m_window;
    QPointingDevice *m_touch = nullptr;
    QPointF m_last;
    Qt::MouseButtons m_mouseButtons = Qt::NoButton;
    int m_expects = 0;
    int m_failed = 0;
};

class InputReplayPlugin : public QGenericPlugin
{
    Q_OBJECT
    Q_PLUGIN_METADATA(IID QGenericPluginFactoryInterface_iid FILE "input-replay.json")
public:
    QObject *create(const QString &key, const QString &specification) override
    {
        if (key.compare(QLatin1String("elise-replay"), Qt::CaseInsensitive) != 0)
            return nullptr;
        return new InputReplay(specification);
    }
};

#include "InputReplay.moc"
