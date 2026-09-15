#pragma once

#include <QAudioFormat>
#include <QByteArray>
#include <QObject>
#include <QString>

class QAudioSource;
class QIODevice;
class QMediaDevices;
class QProcess;
class QTimer;

// Push-to-talk dictation for the on-screen keyboard.
//
// Captures 16 kHz mono PCM through Qt Multimedia, stops on its own once the
// speaker goes quiet, and hands the clip to whisper.cpp for transcription. The
// engine runs as a child process rather than being linked in: it keeps the
// model out of elise's address space, lets the binary and model be swapped
// without a rebuild, and means a crash in inference cannot take the UI down.
//
// Everything is configurable by environment variable so the desktop dev loop
// and the image can point at different paths:
//
//   ELISE_WHISPER_BIN     whisper-cli binary      (default: found on PATH)
//   ELISE_WHISPER_MODEL   ggml model file         (default: first one found)
//   ELISE_SPEECH_LANG     recognition language    (default: pt)
class SpeechController : public QObject
{
    Q_OBJECT
    // False when there is no capture device, no engine binary or no model. The
    // keyboard greys the mic key out rather than offering a dead button.
    Q_PROPERTY(bool available READ available NOTIFY availableChanged)
    Q_PROPERTY(bool listening READ listening NOTIFY listeningChanged)
    Q_PROPERTY(bool busy READ busy NOTIFY busyChanged)
    // 0..1 RMS of the most recent chunk, for the level ring on the mic key.
    Q_PROPERTY(qreal level READ level NOTIFY levelChanged)
    Q_PROPERTY(QString status READ status NOTIFY statusChanged)
    Q_PROPERTY(QString unavailableReason READ unavailableReason NOTIFY availableChanged)

public:
    explicit SpeechController(QObject *parent = nullptr);
    ~SpeechController() override;

    bool available() const;
    bool listening() const { return m_listening; }
    bool busy() const { return m_busy; }
    qreal level() const { return m_level; }
    QString status() const { return m_status; }
    QString unavailableReason() const { return m_unavailableReason; }

public slots:
    // Tapping the mic key: start listening, or stop early and transcribe what
    // has been said so far.
    void toggle();
    void start();
    void stop();
    void cancel();

signals:
    void availableChanged();
    void listeningChanged();
    void busyChanged();
    void levelChanged();
    void statusChanged();
    void textRecognized(const QString &text);
    void failed(const QString &reason);

private:
    void readChunk();
    void finishCapture(bool transcribe);
    void transcribe();
    void setListening(bool v);
    void setBusy(bool v);
    void setStatus(const QString &s);
    void setLevel(qreal v);
    void resolveEngine();

    // Device formats are not negotiable everywhere; when 16 kHz mono Int16 is
    // refused we record in whatever the device offers and convert here.
    QByteArray toWhisperPcm(const QByteArray &raw) const;
    QByteArray wavContainer(const QByteArray &pcm16k) const;

    QAudioSource *m_source = nullptr;
    QIODevice *m_io = nullptr;         // owned by m_source
    QMediaDevices *m_devices = nullptr;
    QProcess *m_proc = nullptr;
    QTimer *m_silenceTimer = nullptr;
    QTimer *m_maxTimer = nullptr;

    QAudioFormat m_format;
    QByteArray m_pcm;
    QString m_bin;
    QString m_model;
    QString m_lang;
    QString m_status;
    QString m_unavailableReason;
    QString m_tmpWav;

    bool m_listening = false;
    bool m_busy = false;
    bool m_heardSpeech = false;
    qreal m_level = 0.0;

    // Room tone measured over the first kCalibrateMs of each session.
    qreal m_noiseFloor = 0.0;
    qreal m_floorAccum = 0.0;
    int m_floorCount = 0;
    bool m_floorDone = false;
};
