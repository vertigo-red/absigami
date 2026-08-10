// Copyright 2026 Markov Dmitry Mikhailovich

#include "cbzreader.h"

#include "themeutils.h"

#include <KZip>

#include <QCollator>
#include <QFileInfo>

#include <algorithm>
#include <memory>

CbzReader::CbzReader(QObject *parent)
    : BookDocumentBase(parent) {
}

CbzReader::~CbzReader() = default;

void CbzReader::setSource(const QString &path) {
    if (m_source == path)
        return;
    m_source = path;
    emit sourceChanged();
    load();
}

void CbzReader::load() {
    m_entries.clear();
    m_pageCount = 0;
    m_currentPage = 0;
    m_zip = std::make_unique<KZip>(m_source);
    if (!m_zip->open(QIODevice::ReadOnly)) {
        emit loaded();
        emit currentPageChanged();
        return;
    }
    const KArchiveDirectory *root = m_zip->directory();
    if (!root) {
        emit loaded();
        emit currentPageChanged();
        return;
    }
    static const QStringList suffixes = {
        QStringLiteral("jpg"), QStringLiteral("jpeg"),
        QStringLiteral("png"), QStringLiteral("gif"),
        QStringLiteral("webp"), QStringLiteral("bmp")
    };
    const QStringList names = root->entries();
    for (const QString &name : names) {
        if (root->file(name)
            && suffixes.contains(QFileInfo(name).suffix().toLower())) {
            m_entries.append(name);
        }
    }
    QCollator collator;
    collator.setNumericMode(true);
    std::sort(m_entries.begin(), m_entries.end(), collator);
    m_pageCount = m_entries.size();
    emit loaded();
    emit currentPageChanged();
}

int CbzReader::count() const {
    return m_pageCount;
}

void CbzReader::setPageTheme(int theme) {
    theme = qBound(0, theme, 2);
    if (m_pageTheme == theme)
        return;
    m_pageTheme = theme;
    emit pageThemeChanged();
    emit currentPageChanged();
}

QImage CbzReader::image() const {
    if (m_entries.isEmpty())
        return {};
    const auto *file = m_zip->directory()->file(m_entries.at(m_currentPage));
    if (!file)
        return {};
    return applyPageTheme(
        QImage::fromData(file->data()), m_pageTheme);
}
