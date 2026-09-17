#pragma once
#include <QObject>
#include <QTimer>

// QMC5883L magnetometer — the compass die sitting next to the GPS on the
// BN-880 module, on I2C bus 1 at 0x0d.
//
// Why this exists: the u-blox only reports course-over-ground, which is
// derived from successive fixes and is pure noise below walking pace. That is
// why the map snapped back to north at every traffic light. The magnetometer
// measures the field directly, so heading survives standstill.
//
// Readings are hard-iron corrected. A car is a lump of steel with its own
// permanent field, so an uncorrected compass in a dashboard reads a fixed
// offset that no amount of averaging removes — calibration is not optional
// here, it is what makes the number mean anything.
class CompassController : public QObject {
    Q_OBJECT

    Q_PROPERTY(bool   available   READ available   NOTIFY availableChanged)
    Q_PROPERTY(bool   valid       READ valid       NOTIFY headingChanged)
    Q_PROPERTY(double heading     READ heading     NOTIFY headingChanged)
    Q_PROPERTY(double fieldStrength READ fieldStrength NOTIFY headingChanged)
    Q_PROPERTY(double declination READ declination WRITE setDeclination NOTIFY declinationChanged)
    // Mounting offset, kept apart from declination on purpose. Declination
    // is a property of where the car is; this is the angle between the
    // sensor X axis and the direction the vehicle faces, and it changes
    // only if the module is physically repositioned. Folding both into one
    // number means moving the module silently corrupts the geographic
    // correction, and vice versa.
    Q_PROPERTY(double mountOffset READ mountOffset NOTIFY declinationChanged)
    Q_PROPERTY(bool   calibrated  READ calibrated  NOTIFY calibrationChanged)
    Q_PROPERTY(bool   calibrating READ calibrating NOTIFY calibrationChanged)
    Q_PROPERTY(double calibrationProgress READ calibrationProgress NOTIFY calibrationChanged)
    // Sector counts, not a percentage. A bare percent that does not move
    // gives no clue that the sensor has to be physically turned — "3 de
    // 12 setores" does.
    Q_PROPERTY(int calibrationSectors READ calibrationSectors NOTIFY calibrationChanged)
    Q_PROPERTY(int calibrationSectorsNeeded READ calibrationSectorsNeeded CONSTANT)
    // Bitmask of covered sectors, so the UI can draw *which* part of the
    // circle is still missing instead of only how much. A bare count says
    // "keep turning"; the dial says "turn that way".
    Q_PROPERTY(int calibrationSectorMask READ calibrationSectorMask NOTIFY calibrationChanged)
    Q_PROPERTY(int calibrationSectorCount READ calibrationSectorCount CONSTANT)
    // Where the sensor points *within the sweep*, in the same frame the
    // sectors are binned in. Before calibration `heading` is the angle of
    // the whole field vector, which the hard-iron offset dominates — it
    // barely moves as the module turns, which is why a needle driven by it
    // looked stuck while the sectors were filling correctly. This is the
    // deviation from the running centre, which is the quantity that is
    // meaningful mid-sweep.
    Q_PROPERTY(double calibrationBearing READ calibrationBearing NOTIFY calibrationChanged)

public:
    explicit CompassController(QObject *parent = nullptr);
    ~CompassController() override;

    bool   available()   const { return m_fd >= 0; }
    bool   valid()       const { return m_valid; }
    double heading()     const { return m_heading; }
    double fieldStrength() const { return m_field; }
    double declination() const { return m_declination; }
    double mountOffset() const { return m_mountOffset; }
    void   setDeclination(double deg);
    bool   calibrated()  const { return m_calibrated; }
    bool   calibrating() const { return m_calibrating; }
    double calibrationProgress() const;
    int    calibrationSectors() const;
    int    calibrationSectorsNeeded() const;
    int    calibrationSectorMask() const { return int(m_bins); }
    int    calibrationSectorCount() const;
    double calibrationBearing() const { return m_calBearing; }
    // True once the sweep actually covers enough of the circle to solve
    // the hard-iron offset. Exposed so the UI can say why it is waiting.
    Q_INVOKABLE bool calibrationUsable() const;

    // Drive the car in a slow full circle (or spin the module by hand on the
    // bench) while this runs — it tracks the min/max the field reaches on each
    // axis, and the centre of that ellipse is the hard-iron offset.
    Q_INVOKABLE void startCalibration();
    Q_INVOKABLE void finishCalibration();
    Q_INVOKABLE void clearCalibration();
    // Point the module at a known bearing and call this; the difference
    // becomes the mounting offset.
    Q_INVOKABLE void setNorthReference(double actualBearing = 0.0);

signals:
    void availableChanged();
    void headingChanged();
    void declinationChanged();
    void calibrationChanged();

private slots:
    void poll();

private:
    bool openDevice();
    bool writeReg(quint8 reg, quint8 val);
    bool readBlock(quint8 reg, quint8 *buf, int len);
    void migrateLegacySettings();
    void loadCalibration();
    void saveCalibration();

    int     m_fd    = -1;
    QTimer *m_timer = nullptr;
    QTimer *m_probe = nullptr;   // retries openDevice() while absent
    int     m_readFailures = 0;

    bool   m_valid   = false;
    double m_heading = 0;
    double m_field   = 0;
    double m_declination = 0;
    double m_mountOffset = 0;

    // Heading is an angle, so it is smoothed as a unit vector. Averaging the
    // degrees directly would swing the needle the long way round every time
    // the reading crosses the 359/0 seam.
    double m_smSin = 0, m_smCos = 0;
    bool   m_haveSm = false;

    bool   m_calibrating = false;
    bool   m_calibrated  = false;
    bool   m_haveBounds  = false;
    double m_minX = 0, m_maxX = 0, m_minY = 0, m_maxY = 0;
    quint16 m_bins = 0;
    double  m_calBearing = 0;   // deviation angle of the latest sample              // 12 sectors visited during calibration
    double m_offX = 0, m_offY = 0;   // hard-iron centre
    double m_sclX = 1, m_sclY = 1;   // soft-iron axis scaling
};
