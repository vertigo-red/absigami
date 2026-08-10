// Copyright 2026 Markov Dmitry Mikhailovich

#include "bookdocumentbase.h"

#include <QtMath>

BookDocumentBase::BookDocumentBase(QObject *parent)
    : QObject(parent) {
}

void BookDocumentBase::setCurrentPage(int page) {
    const int p = qBound(0, page, qMax(0, m_pageCount - 1));
    if (m_currentPage == p)
        return;
    m_currentPage = p;
    emit currentPageChanged();
    emit fractionChanged();
    onPageChanged();
}

void BookDocumentBase::goToFraction(double fraction) {
    fraction = qBound(0.0, fraction, 1.0);
    if (m_pageCount <= 1) {
        setCurrentPage(0);
        return;
    }
    setCurrentPage(qRound(fraction * (m_pageCount - 1)));
}

void BookDocumentBase::next() {
    setCurrentPage(m_currentPage + 1);
}

void BookDocumentBase::prev() {
    setCurrentPage(m_currentPage - 1);
}

int BookDocumentBase::pageCount() const {
    return m_pageCount;
}

int BookDocumentBase::currentPage() const {
    return m_currentPage;
}

double BookDocumentBase::fraction() const {
    if (m_pageCount <= 1)
        return 0.0;
    return static_cast<double>(m_currentPage)
        / static_cast<double>(m_pageCount - 1);
}

void BookDocumentBase::onPageChanged() {
}
