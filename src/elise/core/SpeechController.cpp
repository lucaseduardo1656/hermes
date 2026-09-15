#include "SpeechController.h"

#include <QAudioDevice>
#include <QAudioSource>
#include <QDataStream>
#include <QDebug>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QIODevice>
#include <QMediaDevices>
#include <QProcess>
#include <QStandardPaths>
#include <QThread>
#include <QTimer>

#include <cmath>

namespace {

constexpr int    kWhisperRate   = 16000;  // whisper.cpp only accepts 16 kHz mono
constexpr int    kSilenceMs     = 900;    // quiet this long after speech ends the clip
constexpr int    kMaxClipMs     = 15000;  // hard ceiling, also the no-speech timeout
constexpr int    kMinClipMs     = 350;    // shorter than this is a mis-tap, not a phrase
constexpr qreal  kFloorMinimum  = 0.015;  // absolute gate, for a silent room
constexpr qreal  kFloorFactor   = 3.0;    // ... or this much above the measured noise
constexpr qint64 kCalibrateMs   = 300;    // window used to measure the noise floor

// Where a ggml model may reasonably live, most specific first.
const char *const kModelDirs[] = {
    "/usr/share/whisper.cpp",
    "/usr/share/whisper",
    "/var/lib/hermes/whisper",
};

qint64 bytesToMs(qint64 bytes, const QAudioFormat &f)
{
    return f.isValid() ? f.durationForBytes(bytes) / 1000 : 0;
}

} // namespace

SpeechController::SpeechController(QObject *parent)
    : QObject(parent)
    , m_devices(new QMediaDevices(this))
    , m_lang(qEnvironmentVariable("ELISE_SPEECH_LANG", QStringLiteral("pt")))
{
    m_tmpWav = QDir(QStandardPaths::writableLocation(QStandardPaths::TempLocation))
                   .filePath(QStringLiteral("elise-dictation.wav"));

    m_silenceTimer = new QTimer(this);
    m_silenceTimer->setSingleShot(true);
    m_silenceTimer->setInterval(kSilenceMs);
    connect(m_silenceTimer, &QTimer::timeout, this, [this] { finishCapture(true); });

    m_maxTimer = new QTimer(this);
    m_maxTimer->setSingleShot(true);
    m_maxTimer->setInterval(kMaxClipMs);
    connect(m_maxTimer, &QTimer::timeout, this, [this] { finishCapture(m_heardSpeech); });

    // A USB mic or a Bluetooth headset can appear long after startup.
    connect(m_devices, &QMediaDevices::audioInputsChanged, this, [this] {
        resolveEngine();
        emit availableChanged();
    });

    resolveEngine();
}

SpeechController::~SpeechController()
{
    if (m_source)
        m_source->stop();
}

// ── Engine discovery ────────────────────────────────────────────────────────

void SpeechController::resolveEngine()
{
    m_bin = qEnvironmentVariable("ELISE_WHISPER_BIN");
    if (m_bin.isEmpty())
        m_bin = QStandardPaths::findExecutable(QStringLiteral("whisper-cli"));

    m_model = qEnvironmentVariable("ELISE_WHISPER_MODEL");
    if (m_model.isEmpty()) {
        for (const char *dir : kModelDirs) {
            const QFileInfoList hits = QDir(QString::fromLatin1(dir))
                                           .entryInfoList({QStringLiteral("ggml-*.bin")},
                                                          QDir::Files, QDir::Name);
            if (!hits.isEmpty()) { m_model = hits.first().absoluteFilePath(); break; }
        }
    }

    // Report the first thing that is actually missing, so the UI can say why.
    if (QMediaDevices::audioInputs().isEmpty())
        m_unavailableReason = tr("no microphone");
    else if (m_bin.isEmpty() || !QFileInfo::exists(m_bin))
        m_unavailableReason = tr("whisper-cli not installed");
    else if (m_model.isEmpty() || !QFileInfo::exists(m_model))
        m_unavailableReason = tr("no speech model");
    else
        m_unavailableReason.clear();
}

bool SpeechController::available() const
{
    return m_unavailableReason.isEmpty();
}

// ── Capture ─────────────────────────────────────────────────────────────────

void SpeechController::toggle()
{
    if (m_listening) finishCapture(true);
    else             start();
}

void SpeechController::start()
{
    if (m_listening || m_busy)
        return;

    resolveEngine();
    if (!available()) {
        emit availableChanged();
        emit failed(m_unavailableReason);
        return;
    }

    const QAudioDevice dev = QMediaDevices::defaultAudioInput();

    // Ask for exactly what whisper wants; fall back to the device's own
    // preference and convert afterwards rather than failing outright.
    QAudioFormat fmt;
    fmt.setSampleRate(kWhisperRate);
    fmt.setChannelCount(1);
    fmt.setSampleFormat(QAudioFormat::Int16);
    if (!dev.isFormatSupported(fmt)) {
        fmt = dev.preferredFormat();
        if (fmt.sampleFormat() != QAudioFormat::Int16
            && fmt.sampleFormat() != QAudioFormat::Float) {
            QAudioFormat probe = fmt;
            probe.setSampleFormat(QAudioFormat::Int16);
            if (dev.isFormatSupported(probe))
                fmt = probe;
        }
    }
    if (!fmt.isValid()) {
        emit failed(tr("microphone format not supported"));
        return;
    }

    m_format = fmt;
    m_pcm.clear();
    m_heardSpeech = false;
    m_level = 0.0;
    m_noiseFloor = 0.0;
    m_floorAccum = 0.0;
    m_floorCount = 0;
    m_floorDone = false;

    delete m_source;
    m_source = new QAudioSource(dev, fmt, this);
    m_io = m_source->start();
    if (!m_io) {
        emit failed(tr("could not open the microphone"));
        delete m_source;
        m_source = nullptr;
        return;
    }
    connect(m_io, &QIODevice::readyRead, this, &SpeechController::readChunk);

    m_maxTimer->start();
    setStatus(tr("Ouvindo…"));
    setListening(true);
}

void SpeechController::readChunk()
{
    if (!m_io || !m_listening)
        return;

    const QByteArray chunk = m_io->readAll();
    if (chunk.isEmpty())
        return;
    m_pcm.append(chunk);

    // RMS of this chunk, normalised to 0..1.
    qreal sum = 0.0;
    qsizetype n = 0;
    if (m_format.sampleFormat() == QAudioFormat::Int16) {
        const auto *s = reinterpret_cast<const qint16 *>(chunk.constData());
        n = chunk.size() / qsizetype(sizeof(qint16));
        for (qsizetype i = 0; i < n; ++i) { const qreal v = s[i] / 32768.0; sum += v * v; }
    } else if (m_format.sampleFormat() == QAudioFormat::Float) {
        const auto *s = reinterpret_cast<const float *>(chunk.constData());
        n = chunk.size() / qsizetype(sizeof(float));
        for (qsizetype i = 0; i < n; ++i) { const qreal v = s[i]; sum += v * v; }
    } else if (m_format.sampleFormat() == QAudioFormat::Int32) {
        const auto *s = reinterpret_cast<const qint32 *>(chunk.constData());
        n = chunk.size() / qsizetype(sizeof(qint32));
        for (qsizetype i = 0; i < n; ++i) { const qreal v = s[i] / 2147483648.0; sum += v * v; }
    }
    const qreal rms = n > 0 ? std::sqrt(sum / qreal(n)) : 0.0;
    setLevel(qMin(1.0, rms * 4.0));

    // The first fraction of a second is treated as room tone: in a moving car
    // the noise floor is nowhere near silence, so a fixed gate would either
    // never trigger or never release. Measured once per session, then frozen —
    // recomputing it mid-phrase would drag the gate up over the speaker.
    const qint64 elapsedMs = bytesToMs(m_pcm.size(), m_format);
    if (!m_floorDone) {
        if (elapsedMs <= kCalibrateMs) {
            m_floorAccum += rms;
            ++m_floorCount;
            return;
        }
        m_noiseFloor = m_floorCount > 0 ? m_floorAccum / m_floorCount : 0.0;
        m_floorDone = true;
    }
    const qreal gate = qMax(kFloorMinimum, m_noiseFloor * kFloorFactor);

    if (rms > gate) {
        m_heardSpeech = true;
        m_silenceTimer->start();          // restart: the phrase is still going
        setStatus(tr("Ouvindo…"));
    } else if (m_heardSpeech && !m_silenceTimer->isActive()) {
        m_silenceTimer->start();
    }

}

void SpeechController::finishCapture(bool transcribeIt)
{
    if (!m_listening)
        return;

    m_silenceTimer->stop();
    m_maxTimer->stop();
    if (m_source) {
        m_source->stop();
        m_io = nullptr;
    }
    setListening(false);
    setLevel(0.0);

    const qint64 ms = bytesToMs(m_pcm.size(), m_format);
    if (!transcribeIt || !m_heardSpeech || ms < kMinClipMs) {
        m_pcm.clear();
        setStatus(QString());
        if (transcribeIt && !m_heardSpeech)
            emit failed(tr("nada foi ouvido"));
        return;
    }
    transcribe();
}

void SpeechController::stop()   { finishCapture(true); }
void SpeechController::cancel() { finishCapture(false); }

// ── Transcription ───────────────────────────────────────────────────────────

void SpeechController::transcribe()
{
    QFile wav(m_tmpWav);
    if (!wav.open(QIODevice::WriteOnly | QIODevice::Truncate)) {
        emit failed(tr("could not write the audio clip"));
        m_pcm.clear();
        return;
    }
    wav.write(wavContainer(toWhisperPcm(m_pcm)));
    wav.close();
    m_pcm.clear();

    setBusy(true);
    setStatus(tr("Transcrevendo…"));

    delete m_proc;
    m_proc = new QProcess(this);
    // Leave one core for the UI; inference will happily eat every thread.
    const int threads = qMax(1, qMin(4, QThread::idealThreadCount() - 1));
    m_proc->start(m_bin, {QStringLiteral("-m"), m_model,
                          QStringLiteral("-f"), m_tmpWav,
                          QStringLiteral("-l"), m_lang,
                          QStringLiteral("-t"), QString::number(threads),
                          QStringLiteral("-nt"),      // text only, no timestamps
                          QStringLiteral("-np")});    // no progress chatter

    connect(m_proc, &QProcess::finished, this,
            [this](int code, QProcess::ExitStatus st) {
                const QString out = QString::fromUtf8(m_proc->readAllStandardOutput());
                const QString err = QString::fromUtf8(m_proc->readAllStandardError());
                QFile::remove(m_tmpWav);
                setBusy(false);
                setStatus(QString());

                if (st != QProcess::NormalExit || code != 0) {
                    qWarning() << "SpeechController: whisper-cli failed:" << code
                               << err.trimmed();
                    emit failed(tr("recognition failed"));
                    return;
                }

                // whisper prints the transcript as plain lines; blank lines and
                // its bracketed non-speech markers are not text the user said.
                QStringList kept;
                const QStringList lines = out.split(QLatin1Char('\n'));
                for (const QString &raw : lines) {
                    const QString line = raw.trimmed();
                    if (line.isEmpty())
                        continue;
                    if (line.startsWith(QLatin1Char('[')) && line.endsWith(QLatin1Char(']')))
                        continue;
                    if (line.startsWith(QLatin1Char('(')) && line.endsWith(QLatin1Char(')')))
                        continue;
                    kept << line;
                }
                const QString text = kept.join(QLatin1Char(' ')).simplified();
                if (text.isEmpty())
                    emit failed(tr("nada foi reconhecido"));
                else
                    emit textRecognized(text);
            });

    connect(m_proc, &QProcess::errorOccurred, this, [this](QProcess::ProcessError) {
        setBusy(false);
        setStatus(QString());
        emit failed(tr("could not run the recognizer"));
    });
}

// ── Format conversion ───────────────────────────────────────────────────────

QByteArray SpeechController::toWhisperPcm(const QByteArray &raw) const
{
    const int channels = qMax(1, m_format.channelCount());
    const int rate = m_format.sampleRate() > 0 ? m_format.sampleRate() : kWhisperRate;

    // Decode to mono float first — downmixing before resampling keeps the
    // arithmetic simple and costs nothing at these sizes.
    QList<float> mono;
    if (m_format.sampleFormat() == QAudioFormat::Float) {
        const auto *s = reinterpret_cast<const float *>(raw.constData());
        const qsizetype frames = raw.size() / qsizetype(sizeof(float)) / channels;
        mono.reserve(frames);
        for (qsizetype f = 0; f < frames; ++f) {
            float acc = 0.f;
            for (int c = 0; c < channels; ++c) acc += s[f * channels + c];
            mono.append(acc / channels);
        }
    } else if (m_format.sampleFormat() == QAudioFormat::Int32) {
        const auto *s = reinterpret_cast<const qint32 *>(raw.constData());
        const qsizetype frames = raw.size() / qsizetype(sizeof(qint32)) / channels;
        mono.reserve(frames);
        for (qsizetype f = 0; f < frames; ++f) {
            float acc = 0.f;
            for (int c = 0; c < channels; ++c) acc += float(s[f * channels + c] / 2147483648.0);
            mono.append(acc / channels);
        }
    } else if (m_format.sampleFormat() == QAudioFormat::UInt8) {
        const auto *s = reinterpret_cast<const quint8 *>(raw.constData());
        const qsizetype frames = raw.size() / channels;
        mono.reserve(frames);
        for (qsizetype f = 0; f < frames; ++f) {
            float acc = 0.f;
            for (int c = 0; c < channels; ++c) acc += (s[f * channels + c] - 128) / 128.f;
            mono.append(acc / channels);
        }
    } else {
        const auto *s = reinterpret_cast<const qint16 *>(raw.constData());
        const qsizetype frames = raw.size() / qsizetype(sizeof(qint16)) / channels;
        mono.reserve(frames);
        for (qsizetype f = 0; f < frames; ++f) {
            float acc = 0.f;
            for (int c = 0; c < channels; ++c) acc += s[f * channels + c] / 32768.f;
            mono.append(acc / channels);
        }
    }

    if (rate == kWhisperRate) {
        QByteArray out;
        out.resize(mono.size() * qsizetype(sizeof(qint16)));
        auto *d = reinterpret_cast<qint16 *>(out.data());
        for (qsizetype i = 0; i < mono.size(); ++i)
            d[i] = qint16(qBound(-1.f, mono[i], 1.f) * 32767.f);
        return out;
    }

    // Linear resample. Dictation is speech at close range; the artefacts of a
    // better kernel are not what limits recognition here.
    const qsizetype outFrames = qsizetype(qreal(mono.size()) * kWhisperRate / rate);
    QByteArray out;
    out.resize(outFrames * qsizetype(sizeof(qint16)));
    auto *d = reinterpret_cast<qint16 *>(out.data());
    for (qsizetype i = 0; i < outFrames; ++i) {
        const qreal pos = qreal(i) * rate / kWhisperRate;
        const qsizetype i0 = qsizetype(pos);
        const qsizetype i1 = qMin(i0 + 1, mono.size() - 1);
        const float frac = float(pos - i0);
        const float v = i0 < mono.size() ? mono[i0] * (1.f - frac) + mono[i1] * frac : 0.f;
        d[i] = qint16(qBound(-1.f, v, 1.f) * 32767.f);
    }
    return out;
}

QByteArray SpeechController::wavContainer(const QByteArray &pcm16k) const
{
    const quint32 dataSize = quint32(pcm16k.size());
    const quint16 channels = 1;
    const quint32 rate = kWhisperRate;
    const quint16 bits = 16;
    const quint32 byteRate = rate * channels * bits / 8;
    const quint16 blockAlign = channels * bits / 8;

    QByteArray hdr;
    QDataStream s(&hdr, QIODevice::WriteOnly);
    s.setByteOrder(QDataStream::LittleEndian);
    s.writeRawData("RIFF", 4);
    s << quint32(36 + dataSize);
    s.writeRawData("WAVEfmt ", 8);
    s << quint32(16) << quint16(1) << channels << rate << byteRate << blockAlign << bits;
    s.writeRawData("data", 4);
    s << dataSize;
    return hdr + pcm16k;
}

// ── Property plumbing ───────────────────────────────────────────────────────

void SpeechController::setListening(bool v)
{
    if (m_listening == v) return;
    m_listening = v;
    emit listeningChanged();
}

void SpeechController::setBusy(bool v)
{
    if (m_busy == v) return;
    m_busy = v;
    emit busyChanged();
}

void SpeechController::setStatus(const QString &s)
{
    if (m_status == s) return;
    m_status = s;
    emit statusChanged();
}

void SpeechController::setLevel(qreal v)
{
    if (qFuzzyCompare(m_level + 1.0, v + 1.0)) return;
    m_level = v;
    emit levelChanged();
}
