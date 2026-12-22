#include "pdfbookdocument.h"
#include "themeutils.h"
#include <QJniEnvironment>
#include <QUrl>

PdfBookDocument::PdfBookDocument(QObject *parent) : BookDocumentBase(parent) {}

PdfBookDocument::~PdfBookDocument() {
    m_renderer.callMethod<void>("close");
}

void PdfBookDocument::setSource(const QString &path) {
    if (path == m_source)
        return;
    m_source = path;
    m_currentPage = 0;
    m_image = {};
    emit imageChanged();
    const QUrl url(path);
    auto file = QJniObject::fromString(url.isLocalFile() ? url.toLocalFile() : path);
    m_pageCount = m_renderer.callMethod<jint>("open", "(Ljava/lang/String;)I", file.object<jstring>());
    m_error = m_pageCount || path.isEmpty() ? QString() : tr("Cannot open PDF file");
    emit sourceChanged();
    emit errorChanged();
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
    if (m_pageCount <= 0 || m_viewportWidth <= 0 || m_viewportHeight <= 0)
        return;
    auto result = m_renderer.callObjectMethod("render", "(III)[I", m_currentPage,
        qMin(4096, m_viewportWidth), qMin(4096, m_viewportHeight));
    if (!result.isValid()) {
        m_error = tr("Cannot render PDF page");
        emit errorChanged();
        return;
    }
    QJniEnvironment env;
    auto pixels = result.object<jintArray>();
    jint size[2];
    env->GetIntArrayRegion(pixels, 0, 2, size);
    QImage page(size[0], size[1], QImage::Format_ARGB32);
    if (page.isNull())
        return;
    env->GetIntArrayRegion(pixels, 2, size[0] * size[1], reinterpret_cast<jint *>(page.bits()));
    m_image = applyPageTheme(page, m_pageTheme);
    emit imageChanged();
}
