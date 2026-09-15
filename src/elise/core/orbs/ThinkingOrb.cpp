#include "ThinkingOrb.h"

#include <QElapsedTimer>
#include <QQuickWindow>
#include <QSGGeometry>
#include <QSGGeometryNode>
#include <QSGMaterial>
#include <QSGMaterialShader>

#include <algorithm>
#include <array>
#include <cmath>
#include <cstring>

namespace {

// One clock for every orb, started the first time any orb asks.
double sharedClockSeconds()
{
    static QElapsedTimer timer = [] {
        QElapsedTimer t;
        t.start();
        return t;
    }();
    return timer.nsecsElapsed() / 1e9;
}

struct OrbVertex {
    float cx, cy;
    float ax, ay;
    float kx, ky;
    float hx, hy;
    float kind;
    float r, g, b, a;
};

const QSGGeometry::AttributeSet &orbAttributes()
{
    static const QSGGeometry::Attribute attrs[] = {
        QSGGeometry::Attribute::createWithAttributeType(0, 2, QSGGeometry::FloatType, QSGGeometry::PositionAttribute),
        QSGGeometry::Attribute::createWithAttributeType(1, 2, QSGGeometry::FloatType, QSGGeometry::UnknownAttribute),
        QSGGeometry::Attribute::createWithAttributeType(2, 2, QSGGeometry::FloatType, QSGGeometry::UnknownAttribute),
        QSGGeometry::Attribute::createWithAttributeType(3, 2, QSGGeometry::FloatType, QSGGeometry::UnknownAttribute),
        QSGGeometry::Attribute::createWithAttributeType(4, 1, QSGGeometry::FloatType, QSGGeometry::UnknownAttribute),
        QSGGeometry::Attribute::createWithAttributeType(5, 4, QSGGeometry::FloatType, QSGGeometry::ColorAttribute),
    };
    static const QSGGeometry::AttributeSet set = {6, sizeof(OrbVertex), attrs};
    return set;
}

class OrbShader : public QSGMaterialShader
{
public:
    OrbShader()
    {
        setShaderFileName(VertexStage, QStringLiteral(":/orbs/shaders/orb.vert.qsb"));
        setShaderFileName(FragmentStage, QStringLiteral(":/orbs/shaders/orb.frag.qsb"));
    }

    bool updateUniformData(RenderState &state, QSGMaterial *, QSGMaterial *) override
    {
        QByteArray *buf = state.uniformData();
        Q_ASSERT(buf->size() >= 72);
        bool changed = false;
        if (state.isMatrixDirty()) {
            const QMatrix4x4 m = state.combinedMatrix();
            std::memcpy(buf->data(), m.constData(), 64);
            // Device pixels per item unit: the item→clip scale times half the
            // viewport. The antialiasing ramp is defined in device pixels, so
            // it has to know this even when the item is scaled.
            const QRect vp = state.viewportRect();
            const float ppu = float(std::hypot(m(0, 0) * vp.width() * 0.5, m(1, 0) * vp.height() * 0.5));
            std::memcpy(buf->data() + 68, &ppu, 4);
            changed = true;
        }
        if (state.isOpacityDirty()) {
            const float opacity = state.opacity();
            std::memcpy(buf->data() + 64, &opacity, 4);
            changed = true;
        }
        return changed;
    }
};

class OrbMaterial : public QSGMaterial
{
public:
    OrbMaterial()
    {
        setFlag(Blending, true);
        // The vertex data holds item-local centres, extents and axes. Letting
        // the batch renderer merge this node would pre-transform only the
        // position attribute and leave the rest in the wrong space, so the
        // full matrix must reach the shader.
        setFlag(RequiresFullMatrix, true);
    }
    QSGMaterialType *type() const override
    {
        static QSGMaterialType t;
        return &t;
    }
    QSGMaterialShader *createShader(QSGRendererInterface::RenderMode) const override { return new OrbShader; }
    int compare(const QSGMaterial *other) const override
    {
        return this == other ? 0 : (this < other ? -1 : 1);
    }
};

} // namespace

ThinkingOrb::ThinkingOrb(QQuickItem *parent)
    : QQuickItem(parent)
{
    setFlag(ItemHasContents, true);
    setImplicitSize(64, 64);
}

void ThinkingOrb::setState(State s)
{
    if (m_state == s)
        return;
    m_state = s;
    m_resolvedValid = false;
    emit stateChanged();
    update();
}

void ThinkingOrb::setPreset(int p)
{
    const int snapped = orbs::presetSizeFor(p);
    if (m_preset == snapped)
        return;
    m_preset = snapped;
    m_resolvedValid = false;
    emit presetChanged();
    update();
}

void ThinkingOrb::setDark(bool d)
{
    if (m_dark == d)
        return;
    m_dark = d;
    emit darkChanged();
    update();
}

void ThinkingOrb::setColor(const QColor &c)
{
    if (m_color == c)
        return;
    m_color = c;
    emit colorChanged();
    update();
}

void ThinkingOrb::setSpeed(qreal s)
{
    if (qFuzzyCompare(m_speed, s))
        return;
    // Keep a paused orb where it is; a live one simply follows the new rate.
    if (m_paused)
        m_pausedAt = m_pausedAt / m_speed * s;
    m_speed = s;
    emit speedChanged();
    update();
}

void ThinkingOrb::setPaused(bool p)
{
    if (m_paused == p)
        return;
    if (p)
        m_pausedAt = liveTime();
    m_paused = p;
    emit pausedChanged();
    update();
}

void ThinkingOrb::setFrozenTime(qreal t)
{
    if (qFuzzyCompare(m_frozenTime + 1.0, t + 1.0))
        return;
    m_frozenTime = t;
    emit frozenTimeChanged();
    update();
}

const orbs::Resolved &ThinkingOrb::resolved()
{
    if (!m_resolvedValid) {
        m_resolved = orbs::resolvePreset(orbs::State(m_state), m_preset);
        m_resolvedValid = true;
    }
    return m_resolved;
}

double ThinkingOrb::liveTime() const
{
    // t = elapsedSeconds × preset speed × user speed, as upstream's clock.
    const double presetSpeed = m_resolvedValid
        ? m_resolved.speed
        : orbs::resolvePreset(orbs::State(m_state), m_preset).speed;
    return sharedClockSeconds() * presetSpeed * m_speed;
}

bool ThinkingOrb::animating() const
{
    return isVisible() && !m_paused && m_frozenTime < 0 && width() > 0 && height() > 0;
}

void ThinkingOrb::itemChange(ItemChange change, const ItemChangeData &value)
{
    if (change == ItemSceneChange) {
        QObject::disconnect(m_frameConnection);
        if (value.window) {
            // afterAnimating fires on the GUI thread once per rendered frame;
            // asking for another update from it runs the orb at the display's
            // own rate and stops by itself when the window stops rendering.
            m_frameConnection = connect(value.window, &QQuickWindow::afterAnimating, this, [this] {
                if (animating())
                    update();
            });
        }
    } else if (change == ItemVisibleHasChanged) {
        update();
    }
    QQuickItem::itemChange(change, value);
}

QSGNode *ThinkingOrb::updatePaintNode(QSGNode *old, UpdatePaintNodeData *)
{
    const double side = std::min(width(), height());
    if (side <= 0) {
        delete old;
        return nullptr;
    }

    const orbs::Resolved &res = resolved();
    const double design = m_preset;
    const double t = m_frozenTime >= 0 ? m_frozenTime : (m_paused ? m_pausedAt : liveTime());
    const orbs::Frame frame = orbs::frame(res.mode, design, t, res.opts);

    auto *node = static_cast<QSGGeometryNode *>(old);
    if (!node) {
        node = new QSGGeometryNode;
        auto *geometry = new QSGGeometry(orbAttributes(), 0, 0, QSGGeometry::UnsignedShortType);
        geometry->setDrawingMode(QSGGeometry::DrawTriangles);
        geometry->setVertexDataPattern(QSGGeometry::StreamPattern);
        geometry->setIndexDataPattern(QSGGeometry::StreamPattern);
        node->setGeometry(geometry);
        node->setMaterial(new OrbMaterial);
        node->setFlags(QSGNode::OwnsGeometry | QSGNode::OwnsMaterial);
    }

    // 16-bit indices: four corners a mark caps a frame at 16383 marks, an
    // order of magnitude above the densest shipped preset.
    constexpr std::size_t kMaxMarks = 16383;
    const std::size_t lineCount = std::min(frame.lines.size(), kMaxMarks);
    const std::size_t dotCount = std::min(frame.dots.size(), kMaxMarks - lineCount);
    const std::size_t marks = lineCount + dotCount;

    QSGGeometry *geometry = node->geometry();
    geometry->allocate(int(marks * 4), int(marks * 6));
    auto *v = static_cast<OrbVertex *>(geometry->vertexData());
    quint16 *idx = geometry->indexDataAsUShort();

    // Design px → item px, centred in the item's box.
    const double s = side / design;
    const double ox = (width() - side) / 2;
    const double oy = (height() - side) / 2;

    const float tr = float(m_color.redF()), tg = float(m_color.greenF()), tb = float(m_color.blueF());
    const float ta = float(m_color.alphaF());
    // Upstream's ink rule, quantised to 8 bits exactly as the canvas does, then
    // premultiplied for the scene graph.
    auto ink = [&](double white, double alpha) {
        const double w = std::clamp(white, 0.0, 1.0);
        const float g = float(std::floor((m_dark ? 1 - w : w) * 255 + 0.5) / 255);
        const float a = float(std::clamp(alpha, 0.0, 1.0)) * ta;
        return std::array<float, 4>{tr * g * a, tg * g * a, tb * g * a, a};
    };

    std::size_t n = 0;
    auto quad = [&](double cx, double cy, double ax, double ay, double hx, double hy, float kind,
                    const std::array<float, 4> &c) {
        static constexpr float corners[4][2] = {{-1, -1}, {1, -1}, {1, 1}, {-1, 1}};
        const quint16 base = quint16(n * 4);
        for (int i = 0; i < 4; ++i) {
            OrbVertex &o = v[n * 4 + std::size_t(i)];
            o.cx = float(ox + cx * s);
            o.cy = float(oy + cy * s);
            o.ax = float(ax);
            o.ay = float(ay);
            o.kx = corners[i][0];
            o.ky = corners[i][1];
            o.hx = float(hx * s);
            o.hy = float(hy * s);
            o.kind = kind;
            o.r = c[0];
            o.g = c[1];
            o.b = c[2];
            o.a = c[3];
        }
        const quint16 tri[6] = {base, quint16(base + 1), quint16(base + 2), base, quint16(base + 2), quint16(base + 3)};
        std::memcpy(idx + n * 6, tri, sizeof tri);
        ++n;
    };

    // Lines first, so nodes sit on top of their edges.
    for (std::size_t i = 0; i < lineCount; ++i) {
        const orbs::Line &l = frame.lines[i];
        const double dx = l.x2 - l.x1, dy = l.y2 - l.y1;
        const double len = std::hypot(dx, dy);
        const double ax = len > 0 ? dx / len : 1, ay = len > 0 ? dy / len : 0;
        quad((l.x1 + l.x2) / 2, (l.y1 + l.y2) / 2, ax, ay, len / 2, l.w / 2, 1.0f, ink(l.white, l.a));
    }
    // Dots arrive z-sorted from the engine; draw order is array order.
    for (std::size_t i = 0; i < dotCount; ++i) {
        const orbs::Dot &d = frame.dots[i];
        quad(d.x, d.y, 1, 0, d.r, d.r, 0.0f, ink(d.white, d.a));
    }

    node->markDirty(QSGNode::DirtyGeometry | QSGNode::DirtyMaterial);
    return node;
}
