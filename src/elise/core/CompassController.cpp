#include "CompassController.h"

#include <QSettings>
#include <QFile>
#include <QDebug>
#include <QtMath>

#include <fcntl.h>
#include <unistd.h>
#include <sys/ioctl.h>
#include <linux/i2c-dev.h>

namespace {
constexpr const char *kBus     = "/dev/i2c-1";
constexpr int         kAddr    = 0x0d;   // QMC5883L
constexpr quint8      kRegData = 0x00;   // X/Y/Z, 6 bytes, LSB first
constexpr quint8      kRegStatus  = 0x06;   // bit0 DRDY
constexpr quint8      kRegCtrl1   = 0x09;
constexpr quint8      kRegCtrl2   = 0x0a;
constexpr quint8      kRegSetReset= 0x0b;

// OSR=512 (00) | RNG=8G (01) | ODR=100Hz (10) | MODE=continuous (01)
constexpr quint8 kCtrl1Continuous = 0x19;

constexpr int    kPollMs      = 50;    // 20 Hz — well under the 100 Hz ODR
constexpr double kSmoothAlpha = 0.25;  // vector low-pass; car heading is slow
constexpr int    kBinCount    = 12;
constexpr int    kMinSectors  = 9;      // of kBinCount, before a sweep counts
constexpr double kMinSpan     = 200.0;  // raw counts; below this is noise
constexpr double kMinBinRadius = 120.0; // a sample nearer the centre than
                                        // this is noise, not a bearing
constexpr int    kProbeMs     = 5000;   // retry cadence while absent
constexpr int    kMaxReadFailures = 20; // ~1 s of dead reads before re-probing

double norm360(double deg) {
    deg = std::fmod(deg, 360.0);
    return deg < 0 ? deg + 360.0 : deg;
}
} // namespace

CompassController::CompassController(QObject *parent) : QObject(parent) {
    loadCalibration();

    m_timer = new QTimer(this);
    m_timer->setInterval(kPollMs);
    connect(m_timer, &QTimer::timeout, this, &CompassController::poll);

    // Keep probing while the sensor is absent. A one-shot attempt meant that
    // anything which made the chip unavailable at startup — an I2C bus wedged
    // by a master killed mid-transfer, or the module simply powered up after
    // us — left the compass dead until someone restarted the service, even
    // once the hardware was healthy again. The bus is idle between polls, so
    // a probe every few seconds costs nothing.
    m_probe = new QTimer(this);
    m_probe->setInterval(kProbeMs);
    connect(m_probe, &QTimer::timeout, this, [this]() {
        if (openDevice()) {
            m_probe->stop();
            m_timer->start();
            qInfo() << "CompassController: QMC5883L found on" << kBus;
        }
    });

    if (openDevice()) {
        m_timer->start();
    } else {
        qWarning() << "CompassController: no QMC5883L on" << kBus
                   << "— heading falls back to GPS course, retrying";
        m_probe->start();
    }
}

CompassController::~CompassController() {
    if (m_fd >= 0) ::close(m_fd);
}

bool CompassController::openDevice() {
    m_fd = ::open(kBus, O_RDWR);
    if (m_fd < 0) return false;

    if (::ioctl(m_fd, I2C_SLAVE, kAddr) < 0) {
        ::close(m_fd); m_fd = -1;
        return false;
    }

    // Soft reset, then set the SET/RESET period the datasheet requires before
    // the part will produce stable readings, then go continuous.
    writeReg(kRegCtrl2, 0x80);
    writeReg(kRegSetReset, 0x01);
    if (!writeReg(kRegCtrl1, kCtrl1Continuous)) {
        ::close(m_fd); m_fd = -1;
        return false;
    }

    emit availableChanged();
    return true;
}

bool CompassController::writeReg(quint8 reg, quint8 val) {
    if (m_fd < 0) return false;
    const quint8 buf[2] = { reg, val };
    return ::write(m_fd, buf, 2) == 2;
}

bool CompassController::readBlock(quint8 reg, quint8 *buf, int len) {
    if (m_fd < 0) return false;
    if (::write(m_fd, &reg, 1) != 1) return false;
    return ::read(m_fd, buf, len) == len;
}

void CompassController::poll() {
    quint8 st = 0;
    if (!readBlock(kRegStatus, &st, 1)) {
        // Lost it mid-run — the module was unplugged, or the bus wedged. Drop
        // back to probing instead of polling a dead descriptor forever.
        if (++m_readFailures >= kMaxReadFailures) {
            ::close(m_fd); m_fd = -1;
            m_readFailures = 0;
            m_valid = false;
            m_timer->stop();
            m_probe->start();
            emit availableChanged();
            emit headingChanged();
        }
        return;
    }
    m_readFailures = 0;
    if (!(st & 0x01)) return;               // no fresh sample yet

    quint8 d[6];
    if (!readBlock(kRegData, d, 6)) return;

    const double rawX = static_cast<qint16>(d[0] | (d[1] << 8));
    const double rawY = static_cast<qint16>(d[2] | (d[3] << 8));

    if (m_calibrating) {
        if (!m_haveBounds) {
            m_minX = m_maxX = rawX;
            m_minY = m_maxY = rawY;
            m_haveBounds = true;
        } else {
            m_minX = qMin(m_minX, rawX); m_maxX = qMax(m_maxX, rawX);
            m_minY = qMin(m_minY, rawY); m_maxY = qMax(m_maxY, rawY);
        }
        // Sector coverage, but only for samples that are actually off-centre.
        //
        // The angle here is of the deviation from the running centre, and for a
        // stationary sensor that deviation is noise: a few counts pointing in a
        // random direction every sample. Binned unguarded it sweeps all twelve
        // sectors within seconds of standing still, which is exactly why
        // calibration used to reach 100% without the module being turned at
        // all. Earth's field swings this by thousands of counts when the sensor
        // actually rotates, so requiring a real radius separates a sweep from
        // sitting on a desk.
        const double cx = (m_minX + m_maxX) / 2.0;
        const double cy = (m_minY + m_maxY) / 2.0;
        const double dx = rawX - cx, dy = rawY - cy;
        const double r  = std::hypot(dx, dy);
        if (r >= kMinBinRadius) {
            const double a = norm360(qRadiansToDegrees(std::atan2(-dy, dx)));
            m_bins |= static_cast<quint16>(1u << static_cast<int>(a / (360.0 / kBinCount)));
            m_calBearing = a;
        }
        emit calibrationChanged();
    }

    const double x = (rawX - m_offX) * m_sclX;
    const double y = (rawY - m_offY) * m_sclY;

    m_field = std::hypot(x, y);
    if (m_field < 1.0) {           // sensor saturated or unplugged mid-run
        if (m_valid) { m_valid = false; emit headingChanged(); }
        return;
    }

    // Y is negated: on this part the sensor's axes run opposite to the compass
    // convention, so atan2(y, x) made the reading fall as the module turned
    // clockwise. A mounting offset cannot fix that — an inverted compass turns
    // the map the wrong way at every corner, which is worse than one that is
    // merely rotated.
    const double s = -y / m_field, c = x / m_field;
    if (!m_haveSm) { m_smSin = s; m_smCos = c; m_haveSm = true; }
    else {
        m_smSin += kSmoothAlpha * (s - m_smSin);
        m_smCos += kSmoothAlpha * (c - m_smCos);
    }

    m_heading = norm360(qRadiansToDegrees(std::atan2(m_smSin, m_smCos))
                        + m_declination + m_mountOffset);
    m_valid   = m_calibrated;      // an uncalibrated reading is a number, not a heading
    emit headingChanged();
}

void CompassController::setDeclination(double deg) {
    if (qFuzzyCompare(m_declination, deg)) return;
    m_declination = deg;
    QSettings().setValue("compass/declination", deg);
    emit declinationChanged();
    emit headingChanged();
}

void CompassController::startCalibration() {
    m_calibrating = true;
    m_haveBounds  = false;
    m_bins        = 0;
    emit calibrationChanged();
}

int CompassController::calibrationSectors() const {
    int seen = 0;
    for (int i = 0; i < kBinCount; ++i)
        if (m_bins & (1u << i)) ++seen;
    return seen;
}

int CompassController::calibrationSectorsNeeded() const { return kMinSectors; }
int CompassController::calibrationSectorCount() const { return kBinCount; }

double CompassController::calibrationProgress() const {
    if (!m_calibrating) return m_calibrated ? 1.0 : 0.0;
    int seen = 0;
    for (int i = 0; i < kBinCount; ++i)
        if (m_bins & (1u << i)) ++seen;
    return double(seen) / kBinCount;
}

// Accepting a half-swept calibration is worse than refusing one: the ellipse
// centre would be pulled toward whichever arc was covered, and the result is a
// heading that is confidently wrong. The sector coverage was already being
// tracked for the progress readout — this is the check that was missing, which
// is why calibration appeared to succeed without turning the sensor at all.
bool CompassController::calibrationUsable() const {
    if (!m_haveBounds) return false;
    int seen = 0;
    for (int i = 0; i < kBinCount; ++i)
        if (m_bins & (1u << i)) ++seen;
    if (seen < kMinSectors) return false;
    // Raw counts run in the thousands; a span this small is noise, not a sweep.
    return (m_maxX - m_minX) >= kMinSpan && (m_maxY - m_minY) >= kMinSpan;
}

void CompassController::finishCalibration() {
    if (!calibrationUsable()) {
        // Stay in calibrating state so the progress readout keeps guiding the
        // user, instead of silently ending with a useless result.
        emit calibrationChanged();
        return;
    }
    m_calibrating = false;

    const double spanX = m_maxX - m_minX;
    const double spanY = m_maxY - m_minY;

    m_offX = (m_minX + m_maxX) / 2.0;
    m_offY = (m_minY + m_maxY) / 2.0;

    // Soft-iron: the sweep traces an ellipse rather than a circle, so scale the
    // narrow axis up to match the wide one.
    const double avg = (spanX + spanY) / 2.0;
    m_sclX = avg / spanX;
    m_sclY = avg / spanY;

    m_calibrated = true;
    m_haveSm = false;
    saveCalibration();
    emit calibrationChanged();
    emit headingChanged();
}

// The raw reading is the angle between the sensor's X axis and magnetic
// north — it knows nothing about which way the module was screwed down. Aim
// the module at a bearing you trust and this records the difference, so from
// then on the reading is the direction the *vehicle* faces.
void CompassController::setNorthReference(double actualBearing) {
    const double raw = norm360(m_heading - m_mountOffset);
    m_mountOffset = norm360(actualBearing - raw);
    QSettings().setValue("compass/mountOffset", m_mountOffset);
    m_heading = norm360(raw + m_mountOffset);
    emit declinationChanged();
    emit headingChanged();
}

void CompassController::clearCalibration() {
    m_calibrated = m_calibrating = m_haveBounds = false;
    m_offX = m_offY = 0; m_sclX = m_sclY = 1; m_bins = 0;
    QSettings s;
    s.remove("compass/offX");  s.remove("compass/offY");
    s.remove("compass/sclX");  s.remove("compass/sclY");
    s.remove("compass/calibrated");
    m_valid = false;
    emit calibrationChanged();
    emit headingChanged();
}

// Declination is a property of where the car lives, not of this program, so
// the default comes from config rather than a constant compiled into the
// binary. QSettings still wins once the value has been set at runtime.
static double declinationDefault() {
    QFile f(QStringLiteral("/etc/hermes/compass.conf"));
    if (!f.open(QIODevice::ReadOnly | QIODevice::Text)) return 0.0;
    while (!f.atEnd()) {
        const QString line = QString::fromUtf8(f.readLine()).trimmed();
        if (line.startsWith('#') || !line.contains('=')) continue;
        const QString key = line.section('=', 0, 0).trimmed();
        if (key != QLatin1String("declination")) continue;
        bool ok = false;
        const double v = line.section('=', 1).trimmed().toDouble(&ok);
        if (ok) return v;
    }
    return 0.0;
}

// Calibration used to be written by a default-constructed QSettings before the
// application name was set, so it went to "Unknown Organization/elise.conf"
// and was not read back — the compass came up uncalibrated after every
// restart and the map only turned once the GPS course was usable (~11 km/h).
// Anything left in that file is copied over once.
void CompassController::migrateLegacySettings() {
    QSettings now;
    if (now.contains(QStringLiteral("compass/calibrated"))) return;
    QSettings old(QStringLiteral("Unknown Organization"), QStringLiteral("elise"));
    const QStringList keys = { QStringLiteral("compass/offX"), QStringLiteral("compass/offY"),
                               QStringLiteral("compass/sclX"), QStringLiteral("compass/sclY"),
                               QStringLiteral("compass/calibrated"),
                               QStringLiteral("compass/mountOffset"),
                               QStringLiteral("compass/declination") };
    bool moved = false;
    for (const QString &k : keys) {
        if (!old.contains(k)) continue;
        now.setValue(k, old.value(k));
        moved = true;
    }
    if (moved) {
        now.sync();
        qInfo("CompassController: migrated calibration from the pre-naming settings file");
    }
}

void CompassController::loadCalibration() {
    migrateLegacySettings();
    QSettings s;
    m_declination = s.value("compass/declination", declinationDefault()).toDouble();
    m_mountOffset = s.value("compass/mountOffset", 0.0).toDouble();
    m_calibrated  = s.value("compass/calibrated", false).toBool();
    if (m_calibrated) {
        m_offX = s.value("compass/offX", 0.0).toDouble();
        m_offY = s.value("compass/offY", 0.0).toDouble();
        m_sclX = s.value("compass/sclX", 1.0).toDouble();
        m_sclY = s.value("compass/sclY", 1.0).toDouble();
    }
}

void CompassController::saveCalibration() {
    QSettings s;
    s.setValue("compass/offX", m_offX);
    s.setValue("compass/offY", m_offY);
    s.setValue("compass/sclX", m_sclX);
    s.setValue("compass/sclY", m_sclY);
    s.setValue("compass/calibrated", m_calibrated);
}
