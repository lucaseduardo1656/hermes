#include "IconProvider.h"

#include <QColor>
#include <QFile>
#include <QPainter>
#include <QSvgRenderer>
#include <QUrlQuery>

IconProvider::IconProvider()
    : QQuickImageProvider(QQuickImageProvider::Image)
{
}

QImage IconProvider::requestImage(const QString &id, QSize *size,
                                  const QSize &requestedSize)
{
    // id is "<name>?color=%23rrggbb"; the engine hands it over still
    // percent-encoded, which QUrlQuery decodes.
    const qsizetype q = id.indexOf(u'?');
    const QString name = q < 0 ? id : id.left(q);
    QColor color(Qt::white);
    if (q >= 0) {
        const QUrlQuery query(id.mid(q + 1));
        const QColor c(query.queryItemValue(QStringLiteral("color"), QUrl::FullyDecoded));
        if (c.isValid())
            color = c;
    }

    const QSize px = requestedSize.isValid() && !requestedSize.isEmpty()
                         ? requestedSize : QSize(24, 24);
    if (size)
        *size = px;

    QImage image(px, QImage::Format_ARGB32_Premultiplied);
    image.fill(Qt::transparent);

    QFile file(QStringLiteral(":/icons/") + name + QStringLiteral(".svg"));
    if (!file.open(QIODevice::ReadOnly)) {
        qWarning("IconProvider: no icon named \"%s\"", qPrintable(name));
        return image;
    }
    // Paint opaque, apply the alpha after: an rgba() stroke would double its
    // alpha where round joins overlap.
    QByteArray svg = file.readAll();
    svg.replace("currentColor", color.name(QColor::HexRgb).toLatin1());

    QSvgRenderer renderer(svg);
    QPainter painter(&image);
    painter.setRenderHint(QPainter::Antialiasing);
    painter.setOpacity(color.alphaF());
    renderer.render(&painter, QRectF(QPointF(0, 0), QSizeF(px)));
    return image;
}
