// Copyright 2026 Markov Dmitry Mikhailovich

#include "bookpageitem.h"

#include <QPainter>

BookPageItem::BookPageItem(QQuickItem *parent)
    : QQuickPaintedItem(parent) {
}

void BookPageItem::paint(QPainter *painter) {
    if (m_image.isNull())
        return;
    painter->setRenderHint(QPainter::SmoothPixmapTransform, true);
    const QSizeF itemSize = boundingRect().size();
    const QSize imgSize = m_image.size();
    if (itemSize.isEmpty() || imgSize.isEmpty())
        return;
    qreal scale = qMin(itemSize.width() / imgSize.width(),
                       itemSize.height() / imgSize.height());
    scale = qMin(scale, 1.0);
    QRectF target(0, 0, imgSize.width() * scale, imgSize.height() * scale);
    target.moveCenter(QPointF(itemSize.width() / 2, itemSize.height() / 2));
    painter->drawImage(target, m_image);
}

QImage BookPageItem::image() const {
    return m_image;
}

void BookPageItem::setImage(const QImage &image) {
    if (m_image == image)
        return;
    m_image = image;
    emit imageChanged();
    update();
}
