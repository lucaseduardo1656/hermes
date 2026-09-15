#pragma once
#include <QObject>
#include <QSettings>
#include <QVariantList>

class SystemController : public QObject {
    Q_OBJECT

    Q_PROPERTY(bool darkTheme  READ isDark  WRITE setDark  NOTIFY themeChanged)
    Q_PROPERTY(QString accentKey READ accentKey WRITE setAccentKey NOTIFY themeChanged)
    Q_PROPERTY(QVariantList accentOptions READ accentOptions CONSTANT)
    // Visual language. "m3" is the Material 3 look this shipped with;
    // "nothing" is a squared, near-monochrome variant. Kept switchable
    // rather than replaced so the two can be compared on the device.
    Q_PROPERTY(QString designKey READ designKey WRITE setDesignKey NOTIFY themeChanged)
    Q_PROPERTY(QVariantList designOptions READ designOptions CONSTANT)

    // No colours here. They used to be QColor properties on this object, which
    // let any component read System.accent or System.textPrimary directly and
    // step around the role palette — a second colour API beside Colours. This
    // object now owns theme *state* only; Colours.qml derives every colour
    // from it, accentOptions included.

public:
    explicit SystemController(QObject *parent = nullptr);

    bool isDark() const { return m_dark; }
    QString designKey() const { return m_designKey; }
    void setDesignKey(const QString &k);
    QVariantList designOptions() const;
    void setDark(bool dark);
    QString accentKey()    const { return m_accentKey; }
    void setAccentKey(const QString &k);
    QVariantList accentOptions() const;

signals:
    void themeChanged();

private:
    QSettings m_settings;
    bool      m_dark      = true;
    QString   m_accentKey;
    QString   m_designKey;
};
