#pragma once
#include <QObject>
#include <QSettings>
#include <QVariantList>

class SystemController : public QObject {
    Q_OBJECT

    Q_PROPERTY(bool darkTheme  READ isDark  WRITE setDark  NOTIFY themeChanged)
    Q_PROPERTY(QString accentKey READ accentKey WRITE setAccentKey NOTIFY themeChanged)
    Q_PROPERTY(QVariantList accentOptions READ accentOptions CONSTANT)
    // Visual language. "elise" is the rebrand look (it replaced Material 3);
    // "nothing" is a squared, monospace, near-monochrome variant.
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
