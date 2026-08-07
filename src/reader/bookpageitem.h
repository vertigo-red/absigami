// Copyright 2026 Markov Dmitry Mikhailovich

#pragma once

#include <QImage>
#include <QQuickPaintedItem>

class BookPageItem : public QQuickPaintedItem {
    Q_OBJECT
    Q_PROPERTY(QImage image READ image WRITE setImage NOTIFY imageChanged)

 public:
    explicit BookPageItem(QQuickItem *parent = nullptr);

    void paint(QPainter *painter) override;

    QImage image() const;
    void setImage(const QImage &image);

 signals:
    void imageChanged();

 private:
    QImage m_image;
};
