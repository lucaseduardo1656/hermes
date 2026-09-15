// Pixel parity: the Qt renderer against Chromium's 2D canvas.
//
// The golden test proves the geometry. This proves the drawing — that the
// scene-graph material turns the same dots into the same picture. Reference
// PNGs are upstream's paint() (rgba fill + arc per dot, 8-bit ink, DPR 2) run
// in a real Chromium canvas over upstream's golden dot lists, so any
// difference left here belongs to rasterisation alone.
//
// Writes, per case, the measured difference and a montage (reference | Qt |
// 4× amplified difference) for inspection.
//
// Run: ./orbs_parity <reference-dir> <output-dir>

#include "../core/orbs/ThinkingOrb.h"

#include <QDir>
#include <QGuiApplication>
#include <QImage>
#include <QPainter>
#include <QQuickWindow>

#include <cmath>
#include <cstdio>

int main(int argc, char **argv)
{
    QGuiApplication app(argc, argv);
    if (argc < 3) {
        std::fprintf(stderr, "usage: orbs_parity <reference-dir> <output-dir>\n");
        return 2;
    }
    const QDir refDir(QString::fromLocal8Bit(argv[1]));
    QDir outDir(QString::fromLocal8Bit(argv[2]));
    outDir.mkpath(".");

    constexpr int design = 64;
    constexpr int px = design * 2;  // references are captured at DPR 2
    const QStringList states = {"working", "searching", "solving", "listening", "connecting",
                                "weaving", "composing", "breathing", "shaping"};
    const QList<double> times = {0.6, 1.7, 3.3, 5.1};

    QQuickWindow window;
    window.setColor(Qt::black);
    window.resize(px, px);
    window.show();
    auto *orb = new ThinkingOrb(window.contentItem());
    orb->setSize(QSizeF(px, px));
    orb->setPreset(design);
    orb->setDark(true);

    QImage montage(px * 3 * int(times.size()), px * int(states.size()), QImage::Format_RGB32);
    montage.fill(Qt::darkGray);
    QPainter mp(&montage);

    double worstMean = 0, sumMean = 0;
    int count = 0;
    std::printf("%-22s %8s %8s %8s %9s\n", "case", "mean/255", "max/255", "ink", "centroid");
    for (int si = 0; si < states.size(); ++si) {
        for (int ti = 0; ti < times.size(); ++ti) {
            orb->setState(ThinkingOrb::State(si));
            orb->setFrozenTime(times[ti]);
            QCoreApplication::processEvents();

            const qreal dpr = window.devicePixelRatio();
            QImage ours = window.grabWindow()
                              .copy(0, 0, int(px * dpr), int(px * dpr))
                              .convertToFormat(QImage::Format_ARGB32);
            if (ours.size() != QSize(px, px))
                ours = ours.scaled(px, px, Qt::IgnoreAspectRatio, Qt::SmoothTransformation);

            const QString name = QStringLiteral("%1-64-d-%2").arg(states[si]).arg(times[ti]);
            QImage ref(refDir.filePath(name + ".png"));
            if (ref.isNull()) {
                std::fprintf(stderr, "missing reference %s\n", qPrintable(name));
                return 2;
            }
            ref = ref.convertToFormat(QImage::Format_ARGB32);

            // Both composited over black: the canvas PNG is straight alpha.
            QImage refOnBlack(px, px, QImage::Format_RGB32), diff(px, px, QImage::Format_RGB32);
            double sumAbs = 0, maxAbs = 0, inkRef = 0, inkOurs = 0;
            double cxr = 0, cyr = 0, cxo = 0, cyo = 0;
            for (int y = 0; y < px; ++y) {
                for (int x = 0; x < px; ++x) {
                    const QRgb r = ref.pixel(x, y);
                    const double rv = qGray(r) * qAlpha(r) / 255.0;
                    const double ov = qGray(ours.pixel(x, y));
                    const double d = std::abs(rv - ov);
                    sumAbs += d;
                    maxAbs = std::max(maxAbs, d);
                    inkRef += rv;
                    inkOurs += ov;
                    cxr += rv * x; cyr += rv * y;
                    cxo += ov * x; cyo += ov * y;
                    const int rv8 = int(std::lround(rv));
                    refOnBlack.setPixel(x, y, qRgb(rv8, rv8, rv8));
                    const int d8 = std::min(255, int(d * 4));
                    diff.setPixel(x, y, qRgb(d8, d8 / 3, d8 / 3));
                }
            }
            const double mean = sumAbs / (px * px);
            const double ink = inkRef > 0 ? inkOurs / inkRef : 0;
            const double shift = (inkRef > 0 && inkOurs > 0)
                ? std::hypot(cxo / inkOurs - cxr / inkRef, cyo / inkOurs - cyr / inkRef) : 0;
            std::printf("%-22s %8.2f %8.1f %7.3fx %7.2fpx\n", qPrintable(name), mean, maxAbs, ink, shift);
            worstMean = std::max(worstMean, mean);
            sumMean += mean;
            ++count;

            ours.save(outDir.filePath(name + "-qt.png"));
            const int ox = ti * px * 3, oy = si * px;
            mp.drawImage(ox, oy, refOnBlack);
            mp.drawImage(ox + px, oy, ours);
            mp.drawImage(ox + px * 2, oy, diff);
        }
    }
    mp.end();
    montage.save(outDir.filePath("montage.png"));
    std::printf("\n%d cases — mean of means %.2f/255, worst %.2f/255\n", count, sumMean / count, worstMean);
    return 0;
}
