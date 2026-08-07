// Copyright 2026 Markov Dmitry Mikhailovich

#include "pdfbookdocument.h"

#include <QPdfDocument>

#include <QSizeF>

PdfBookDocument::PdfBookDocument(QObject *parent)
    : QObject(parent)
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

void PdfBookDocument::setCurrentPage(int page) {
    const int p = qBound(0, page, qMax(0, m_pageCount - 1));
    if (m_currentPage == p)
        return;
    m_currentPage = p;
    emit currentPageChanged();
    emit fractionChanged();
    renderCurrent();
}

void PdfBookDocument::goToFraction(double fraction) {
    fraction = qBound(0.0, fraction, 1.0);
    if (m_pageCount <= 1) {
        setCurrentPage(0);
        return;
    }
    setCurrentPage(qRound(fraction * (m_pageCount - 1)));
}

void PdfBookDocument::next() {
    setCurrentPage(m_currentPage + 1);
}

void PdfBookDocument::prev() {
    setCurrentPage(m_currentPage - 1);
}

int PdfBookDocument::pageCount() const {
    return m_pageCount;
}

int PdfBookDocument::currentPage() const {
    return m_currentPage;
}

double PdfBookDocument::fraction() const {
    if (m_pageCount <= 1)
        return 0.0;
    return static_cast<double>(m_currentPage)
        / static_cast<double>(m_pageCount - 1);
}

QImage PdfBookDocument::image() const {
    return m_image;
}

QString PdfBookDocument::error() const {
    return m_error;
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
    if (rendered == m_image)
        return;
    m_image = rendered;
    emit imageChanged();
}
