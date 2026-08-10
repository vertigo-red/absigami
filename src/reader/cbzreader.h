// Copyright 2026 Markov Dmitry Mikhailovich

#pragma once

#include "bookdocumentbase.h"

#include <QImage>
#include <QString>

#include <memory>

class KZip;

class CbzReader : public BookDocumentBase {
    Q_OBJECT
    Q_PROPERTY(QString source WRITE setSource NOTIFY sourceChanged)
    Q_PROPERTY(int pageTheme WRITE setPageTheme NOTIFY pageThemeChanged)
    Q_PROPERTY(int count READ count NOTIFY loaded)
    Q_PROPERTY(QImage image READ image NOTIFY currentPageChanged)

 public:
    explicit CbzReader(QObject *parent = nullptr);
    ~CbzReader() override;

    Q_INVOKABLE void setSource(const QString &path);
    Q_INVOKABLE void setPageTheme(int theme);

    int count() const;
    QImage image() const;

 signals:
    void sourceChanged();
    void loaded();
    void pageThemeChanged();

 private:
    void load();

    std::unique_ptr<KZip> m_zip;
    QString m_source;
    QStringList m_entries;
    int m_pageTheme = 0;
};
