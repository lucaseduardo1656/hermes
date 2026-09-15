#pragma once

#include <QColor>
#include <QMetaObject>
#include <QQuickItem>
#include <qqmlintegration.h>

#include "OrbEngine.h"

// The dotted thinking orb as a native Qt Quick item.
//
// Geometry comes from OrbEngine (the upstream port, golden-tested); this class
// only turns a frame into one scene-graph node — every dot and edge in a
// single draw call, antialiased in a fragment shader. Nothing is rasterised
// on the CPU and no texture is uploaded per frame, which is the difference
// that matters on the Pi's GPU.
//
// Size: upstream tunes two designs, 64 and 20 px, and they are separate
// designs rather than one scaled. `preset` picks the design; the item then
// draws it scaled uniformly to fit its own box, so a 160 px logo is the 64
// design exactly, just larger.
//
// Every instance reads one shared clock, so orbs on screen stay in phase.
class ThinkingOrb : public QQuickItem
{
    Q_OBJECT
    QML_ELEMENT

    Q_PROPERTY(State state READ state WRITE setState NOTIFY stateChanged FINAL)
    Q_PROPERTY(int preset READ preset WRITE setPreset NOTIFY presetChanged FINAL)
    // Light ink for a dark substrate, dark ink for a light one.
    Q_PROPERTY(bool dark READ dark WRITE setDark NOTIFY darkChanged FINAL)
    // Multiplies the monochrome ink. White (the default) is upstream's look;
    // on a dark theme an accent colour tints the near, bright dots.
    Q_PROPERTY(QColor color READ color WRITE setColor NOTIFY colorChanged FINAL)
    Q_PROPERTY(qreal speed READ speed WRITE setSpeed NOTIFY speedChanged FINAL)
    Q_PROPERTY(bool paused READ paused WRITE setPaused NOTIFY pausedChanged FINAL)
    // Engine time to render instead of the live clock; negative means live.
    // Upstream's reduced-motion frame is 0.6, and the parity captures use it.
    Q_PROPERTY(qreal frozenTime READ frozenTime WRITE setFrozenTime NOTIFY frozenTimeChanged FINAL)

public:
    enum State { Working, Searching, Solving, Listening, Connecting, Weaving, Composing, Breathing, Shaping };
    Q_ENUM(State)

    explicit ThinkingOrb(QQuickItem *parent = nullptr);

    State state() const { return m_state; }
    void setState(State s);
    int preset() const { return m_preset; }
    void setPreset(int p);
    bool dark() const { return m_dark; }
    void setDark(bool d);
    QColor color() const { return m_color; }
    void setColor(const QColor &c);
    qreal speed() const { return m_speed; }
    void setSpeed(qreal s);
    bool paused() const { return m_paused; }
    void setPaused(bool p);
    qreal frozenTime() const { return m_frozenTime; }
    void setFrozenTime(qreal t);

signals:
    void stateChanged();
    void presetChanged();
    void darkChanged();
    void colorChanged();
    void speedChanged();
    void pausedChanged();
    void frozenTimeChanged();

protected:
    QSGNode *updatePaintNode(QSGNode *old, UpdatePaintNodeData *) override;
    void itemChange(ItemChange change, const ItemChangeData &value) override;

private:
    bool animating() const;
    double liveTime() const;
    const orbs::Resolved &resolved();

    State m_state = Composing;
    int m_preset = 64;
    bool m_dark = true;
    QColor m_color = Qt::white;
    qreal m_speed = 1.0;
    bool m_paused = false;
    qreal m_frozenTime = -1.0;
    double m_pausedAt = 0.0;

    orbs::Resolved m_resolved{orbs::Mode::Ribbon, 1.0, {}};
    bool m_resolvedValid = false;

    QMetaObject::Connection m_frameConnection;
};
