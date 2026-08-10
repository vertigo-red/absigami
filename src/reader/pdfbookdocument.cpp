// Copyright 2026 Markov Dmitry Mikhailovich

#include "pdfbookdocument.h"

#include "themeutils.h"

#include <QPdfDocument>

#include <QSizeF>

PdfBookDocument::PdfBookDocument(QObject *parent)
    : BookDocumentBase(parent)
    , m_doc(new QPdfDocument(this)) {
    connect(m_doc, &QPdfDocument::pageCountChanged, this,
        [this](int pageCount) {
        m_pageCount = pageCount;
        emit loaded();
        renderCurrent();
    });
}

PdfBookDocument::~PdfBookDocument() = default;

void PdfBookDocument::setSource(const QString &path) {
    if (m_source == path)
        return;
    m_source = path;
    emit sourceChanged();
    m_error.clear();
    emit errorChanged();
    m_doc->load(path);
    if (m_doc->status() != QPdfDocument::Status::Ready) {
        m_error = QStringLiteral("Cannot open PDF file");
        emit errorChanged();
        return;
    }
    m_pageCount = m_doc->pageCount();
    emit loaded();
    renderCurrent();
}

void PdfBookDocument::setViewportWidth(int width) {
    if (m_viewportWidth == width)
        return;
    m_viewportWidth = width;
    renderCurrent();
}

void PdfBookDocument::setViewportHeight(int height) {
    if (m_viewportHeight == height)
        return;
    m_viewportHeight = height;
    renderCurrent();
}

void PdfBookDocument::setPageTheme(int theme) {
    theme = qBound(0, theme, 2);
    if (m_pageTheme == theme)
        return;
    m_pageTheme = theme;
    emit pageThemeChanged();
    renderCurrent();
}

QImage PdfBookDocument::image() const {
    return m_image;
}

QString PdfBookDocument::error() const {
    return m_error;
}

void PdfBookDocument::onPageChanged() {
    renderCurrent();
}

void PdfBookDocument::renderCurrent() {
    if (!m_doc
        || m_doc->status() != QPdfDocument::Status::Ready
        || m_pageCount <= 0
        || m_viewportWidth <= 0 || m_viewportHeight <= 0) {
        return;
    }
    QSizeF points = m_doc->pagePointSize(m_currentPage);
    if (points.isEmpty())
        return;
    const qreal scale = qMin(
        m_viewportWidth / points.width(),
        m_viewportHeight / points.height());
    if (scale <= 0.0)
        return;
    const QSize imageSize(
        qMax(1, static_cast<int>(points.width() * scale)),
        qMax(1, static_cast<int>(points.height() * scale)));
    const QImage rendered = m_doc->render(
        m_currentPage, imageSize,
        QPdfDocumentRenderOptions());
    const QImage themed = applyPageTheme(rendered, m_pageTheme);
    if (themed == m_image)
        return;
    m_image = themed;
    emit imageChanged();
}
