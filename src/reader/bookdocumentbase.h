// Copyright 2026 Markov Dmitry Mikhailovich

#pragma once

#include <QObject>

class BookDocumentBase : public QObject {
    Q_OBJECT
    Q_PROPERTY(double fraction READ fraction WRITE goToFraction
               NOTIFY fractionChanged)

 public:
    explicit BookDocumentBase(QObject *parent = nullptr);

    Q_INVOKABLE void setCurrentPage(int page);
    Q_INVOKABLE void goToFraction(double fraction);
    Q_INVOKABLE void next();
    Q_INVOKABLE void prev();

    int pageCount() const;
    int currentPage() const;
    double fraction() const;

 signals:
    void currentPageChanged();
    void fractionChanged();

 protected:
    int m_pageCount = 0;
    int m_currentPage = 0;

    virtual void onPageChanged();
};
