// Copyright 2026 Markov Dmitry Mikhailovich

#pragma once

#include <QColor>
#include <QGuiApplication>
#include <QImage>
#include <QPainter>
#include <QPalette>

inline QImage flattenOnWhite(const QImage &source) {
    QImage flat(source.size(), QImage::Format_RGB32);
    flat.fill(Qt::white);
    QPainter painter(&flat);
    painter.drawImage(0, 0, source);
    painter.end();
    return flat;
}

inline QImage toneMap(const QImage &source, const QColor &bg,
                      const QColor &fg) {
    const QImage gray = source.convertToFormat(QImage::Format_Grayscale8);
    QImage out(source.size(), QImage::Format_RGB32);
    const int threshold = 48;
    for (int y = 0; y < source.height(); ++y) {
        const QRgb *src = reinterpret_cast<const QRgb *>(
            source.constScanLine(y));
        const uchar *lum = gray.constScanLine(y);
        QRgb *dst = reinterpret_cast<QRgb *>(out.scanLine(y));
        for (int x = 0; x < source.width(); ++x) {
            const int r = qRed(src[x]);
            const int g = qGreen(src[x]);
            const int b = qBlue(src[x]);
            const int max = qMax(r, qMax(g, b));
            const int min = qMin(r, qMin(g, b));
            if (max - min < threshold) {
                const int t = lum[x];
                dst[x] = qRgb(
                    fg.red() + (bg.red() - fg.red()) * t / 255,
                    fg.green() + (bg.green() - fg.green()) * t / 255,
                    fg.blue() + (bg.blue() - fg.blue()) * t / 255);
            } else {
                dst[x] = src[x];
            }
        }
    }
    return out;
}

inline QImage applyPageTheme(const QImage &source, int theme) {
    if (source.isNull())
        return source;
    const QImage flat = flattenOnWhite(source);
    if (theme == 1) {
        const QPalette palette = QGuiApplication::palette();
        return toneMap(flat, palette.color(QPalette::Base),
                       palette.color(QPalette::Text));
    }
    if (theme == 2)
        return toneMap(flat, QColor(0xF5, 0xEF, 0xDE),
                       QColor(0x3B, 0x3B, 0x3B));
    return flat;
}
