#include "GpsController.h"
#include <QJsonDocument>
#include <QJsonObject>
#include <QTimer>

namespace {
constexpr int kMinRetryMs = 1000;
constexpr int kMaxRetryMs = 30000;
}

GpsController::GpsController(QObject *parent) : QObject(parent) {
    m_sock = new QTcpSocket(this);
    connect(m_sock, &QTcpSocket::connected,    this, &GpsController::onConnected);
    connect(m_sock, &QTcpSocket::readyRead,    this, &GpsController::onReadyRead);
    connect(m_sock, &QTcpSocket::disconnected, this, &GpsController::onDisconnected);
    // A refused connection never emits disconnected — Qt emits that only for a
    // socket that actually connected. Without this, the first attempt losing the
    // race against gpsd opening its socket at boot left the app with no GPS for
    // the whole session, and nothing on screen to explain why.
    connect(m_sock, &QTcpSocket::errorOccurred, this,
            [this](QAbstractSocket::SocketError) { scheduleReconnect(); });

    // Grace timer: only mark invalid after 6 s without a good fix.
    m_graceTimer = new QTimer(this);
    m_graceTimer->setSingleShot(true);
    m_graceTimer->setInterval(6000);
    connect(m_graceTimer, &QTimer::timeout, this, [this]() {
        if (m_valid) { m_valid = false; emit positionChanged(); }
    });

    reconnect();
}

// Retry forever, backing off. gpsd can stay down a long time (restarted, or the
// BN-880 re-enumerated); a single fixed retry meant losing GPS for the rest of
// the trip whenever it took longer than that one window to come back.
void GpsController::scheduleReconnect() {
    const int delay = m_retryMs;
    m_retryMs = qMin(m_retryMs * 2, kMaxRetryMs);
    QTimer::singleShot(delay, this, &GpsController::reconnect);
}

void GpsController::reconnect() {
    // connectToHost() on a socket already connecting warns and does nothing.
    if (m_sock->state() != QAbstractSocket::UnconnectedState)
        return;
    m_sock->connectToHost(QStringLiteral("127.0.0.1"), 2947);
}

void GpsController::onConnected() {
    m_retryMs = kMinRetryMs;   // healthy again — next outage starts retrying fast
    m_sock->write("?WATCH={\"enable\":true,\"json\":true}\n");
}

void GpsController::onReadyRead() {
    m_buf += m_sock->readAll();
    int idx;
    while ((idx = m_buf.indexOf('\n')) >= 0) {
        const QByteArray line = m_buf.left(idx);
        m_buf = m_buf.mid(idx + 1);
        parseTpv(line);
    }
}

void GpsController::parseTpv(const QByteArray &line) {
    const QJsonObject obj = QJsonDocument::fromJson(line).object();
    if (obj.value(QStringLiteral("class")).toString() != QLatin1String("TPV"))
        return;

    const int mode = obj.value(QStringLiteral("mode")).toInt();
    if (mode < 2) {
        if (m_valid) { m_valid = false; emit positionChanged(); }
        return;
    }

    m_coord = QGeoCoordinate(
        obj.value(QStringLiteral("lat")).toDouble(),
        obj.value(QStringLiteral("lon")).toDouble(),
        obj.value(QStringLiteral("altHAE")).toDouble());

    m_speed = obj.value(QStringLiteral("speed")).toDouble();

    const QJsonValue track = obj.value(QStringLiteral("track"));
    m_dirValid = !track.isUndefined() && !track.isNull();
    m_dir = m_dirValid ? track.toDouble() : 0.0;

    const QJsonValue epx = obj.value(QStringLiteral("epx"));
    const QJsonValue epy = obj.value(QStringLiteral("epy"));
    m_accValid = !epx.isUndefined() && !epy.isUndefined();
    m_acc = m_accValid ? (epx.toDouble() + epy.toDouble()) / 2.0 : 0.0;

    m_valid = true;
    m_graceTimer->start();   // reset 6 s countdown on every good fix
    emit positionChanged();
}

void GpsController::onDisconnected() {
    // Don't invalidate immediately — let the grace timer do it.
    // This hides brief UDP gaps and TCP reconnects.
    m_graceTimer->start();
    scheduleReconnect();
}
