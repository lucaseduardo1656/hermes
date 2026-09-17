import QtQuick
import Elise

// Speed, the reference's "Operational Efficiency" card: a hero numeral, the
// posted limit, and the last five minutes as a thin line against a dashed
// limit line — spans over the limit drawn in the accent, like the reference's
// orange deviations. Reads GPS and RoadInfo; shows a dash without a fix.
PanelCard {
    id: root

    title: qsTr("Velocidade")

    // One sample a second.
    readonly property int _windowS: 300
    property var _samples: []
    // Speeds in the user's units; the road data's limits are km/h.
    readonly property bool _imperial: Settings.appearance.units === "imperial"
    readonly property real _factor: _imperial ? 0.621371 : 1.0
    readonly property string _unit: _imperial ? "mph" : "km/h"
    readonly property real _kph: GPS.valid ? GPS.speed * 3.6 * _factor : 0
    readonly property int  _limit: Math.round(RoadInfo.speedLimit * _factor)
    property real _peak: 0

    Timer {
        interval: 1000; repeat: true; running: true
        onTriggered: {
            const s = root._samples.slice(-(root._windowS - 1))
            s.push({ v: GPS.valid ? root._kph : NaN, over: RoadInfo.overLimit })
            root._samples = s
            let peak = 0
            for (const p of s) if (p.v > peak) peak = p.v
            root._peak = peak
            _chart.requestPaint()
        }
    }

    Numeral {
        id: _value
        anchors { left: parent.left; top: parent.top }
        major: GPS.valid ? Math.round(root._kph) : "—"
        unit: root._unit
        color: RoadInfo.overLimit ? Colours.palette.m3primary : Colours.palette.m3onSurface
        Behavior on color { CAnim {} }
    }

    Column {
        anchors { right: parent.right; top: parent.top; topMargin: Tokens.spacing.extraSmall }
        spacing: 2
        StyledText {
            anchors.right: parent.right
            text: root._limit > 0 ? qsTr("Limite %1").arg(root._limit) : qsTr("Sem limite")
            color: Colours.palette.m3onSurfaceVariant
            font.pixelSize: Tokens.fontSize.caption
        }
        StyledText {
            anchors.right: parent.right
            text: root._peak > 0 ? qsTr("Máx. %1").arg(Math.round(root._peak)) : ""
            color: Colours.palette.m3outline
            font.pixelSize: Tokens.fontSize.caption
        }
    }

    Canvas {
        id: _chart
        anchors { left: parent.left; right: parent.right; top: _value.bottom; bottom: _axis.top
                  topMargin: Tokens.spacing.small; bottomMargin: Tokens.spacing.extraSmall }
        renderStrategy: Canvas.Immediate

        onPaint: {
            const ctx = getContext("2d")
            ctx.reset()
            const w = width, h = height
            if (w <= 0 || h <= 0) return

            const top = Math.max(root._limit * 1.25, root._peak * 1.1, 60)
            const yOf = v => h - 2 - (v / top) * (h - 4)
            const step = w / (root._windowS - 1)
            const x0 = w - (root._samples.length - 1) * step

            // Dashed reference lines: the limit, and a faint midline.
            ctx.lineWidth = 1
            ctx.setLineDash([4, 5])
            ctx.strokeStyle = Colours.palette.m3outlineVariant
            ctx.beginPath(); ctx.moveTo(0, h / 2); ctx.lineTo(w, h / 2); ctx.stroke()
            if (root._limit > 0) {
                ctx.strokeStyle = Colours.palette.m3onSurfaceVariant
                ctx.beginPath(); ctx.moveTo(0, yOf(root._limit)); ctx.lineTo(w, yOf(root._limit)); ctx.stroke()
            }
            ctx.setLineDash([])

            // The trace, split into runs so over-limit spans take the accent.
            ctx.lineWidth = 1.25
            ctx.lineJoin = "round"
            let run = null
            const flush = () => { if (run) ctx.stroke(); run = null }
            for (let i = 0; i < root._samples.length; ++i) {
                const p = root._samples[i]
                if (isNaN(p.v)) { flush(); continue }
                const x = x0 + i * step, y = yOf(p.v)
                if (run === null || run !== p.over) {
                    flush()
                    run = p.over
                    ctx.strokeStyle = p.over ? Colours.palette.m3primary : Colours.palette.m3onSurfaceVariant
                    ctx.beginPath()
                    if (i > 0 && !isNaN(root._samples[i - 1].v))
                        ctx.moveTo(x - step, yOf(root._samples[i - 1].v))
                    else
                        ctx.moveTo(x, y)
                }
                ctx.lineTo(x, y)
            }
            flush()

            // Now: a white dot at the head of the trace.
            const last = root._samples.length ? root._samples[root._samples.length - 1] : null
            if (last && !isNaN(last.v)) {
                ctx.fillStyle = Colours.palette.m3onSurface
                ctx.beginPath(); ctx.arc(w - 3, yOf(last.v), 3, 0, Math.PI * 2); ctx.fill()
            }
        }
    }

    Item {
        id: _axis
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        height: _axisL.implicitHeight
        StyledText {
            id: _axisL
            text: qsTr("-5 min")
            color: Colours.palette.m3outline
            font.pixelSize: Tokens.fontSize.micro
        }
        StyledText {
            anchors.right: parent.right
            text: qsTr("agora")
            color: Colours.palette.m3outline
            font.pixelSize: Tokens.fontSize.micro
        }
    }
}
