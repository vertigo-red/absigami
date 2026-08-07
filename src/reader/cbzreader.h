// Copyright 2026 Markov Dmitry Mikhailovich

#pragma once

#include <QImage>
#include <QObject>
#include <QString>

#include <memory>

class KZip;

class CbzReader : public QObject {
    Q_OBJECT
    Q_PROPERTY(QString source WRITE setSource NOTIFY sourceChanged)
    Q_PROPERTY(int count READ count NOTIFY loaded)
    Q_PROPERTY(int currentPage READ currentPage WRITE setCurrentPage
               NOTIFY currentPageChanged)
    Q_PROPERTY(double fraction READ fraction WRITE goToFraction
               NOTIFY fractionChanged)
    Q_PROPERTY(QImage image READ image NOTIFY currentPageChanged)

 public:
    explicit CbzReader(QObject *parent = nullptr);
    ~CbzReader() override;

    Q_INVOKABLE void setSource(const QString &path);
    Q_INVOKABLE void setCurrentPage(int page);
    Q_INVOKABLE void goToFraction(double fraction);
    Q_INVOKABLE void next();
    Q_INVOKABLE void prev();

    int count() const;
    int currentPage() const;
    double fraction() const;
    QImage image() const;

 signals:
    void sourceChanged();
    void loaded();
    void currentPageChanged();
    void fractionChanged();

 private:
    void load();

    std::unique_ptr<KZip> m_zip;
    QString m_source;
    QStringList m_entries;
    int m_count = 0;
    int m_currentPage = 0;
};
