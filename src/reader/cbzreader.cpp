// Copyright 2026 Markov Dmitry Mikhailovich

#include "cbzreader.h"

#include <KArchiveEntry>
#include <KZip>

#include <QCollator>
#include <QDir>
#include <QFileInfo>

#include <algorithm>
#include <memory>

CbzReader::CbzReader(QObject *parent)
    : QObject(parent) {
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
    m_count = 0;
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
    m_count = m_entries.size();
    emit loaded();
    emit currentPageChanged();
}

void CbzReader::setCurrentPage(int page) {
    const int p = qBound(0, page, qMax(0, m_count - 1));
    if (m_currentPage == p)
        return;
    m_currentPage = p;
    emit currentPageChanged();
    emit fractionChanged();
}

void CbzReader::goToFraction(double fraction) {
    fraction = qBound(0.0, fraction, 1.0);
    if (m_count <= 1) {
        setCurrentPage(0);
        return;
    }
    setCurrentPage(qRound(fraction * (m_count - 1)));
}

void CbzReader::next() {
    setCurrentPage(m_currentPage + 1);
}

void CbzReader::prev() {
    setCurrentPage(m_currentPage - 1);
}

int CbzReader::count() const {
    return m_count;
}

int CbzReader::currentPage() const {
    return m_currentPage;
}

double CbzReader::fraction() const {
    if (m_count <= 1)
        return 0.0;
    return static_cast<double>(m_currentPage)
        / static_cast<double>(m_count - 1);
}

QImage CbzReader::image() const {
    if (m_entries.isEmpty())
        return {};
    const auto *file = m_zip->directory()->file(m_entries.at(m_currentPage));
    if (!file)
        return {};
    return QImage::fromData(file->data());
}
