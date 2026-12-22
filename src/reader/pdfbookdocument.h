// Copyright 2026 Markov Dmitry Mikhailovich

#pragma once

#include "bookdocumentbase.h"

#include <QImage>
#include <QString>

#ifdef Q_OS_ANDROID
#include <QJniObject>
#else
class QPdfDocument;
#endif

class PdfBookDocument : public BookDocumentBase {
    Q_OBJECT
    Q_PROPERTY(QString source WRITE setSource NOTIFY sourceChanged)
    Q_PROPERTY(int viewportWidth WRITE setViewportWidth)
    Q_PROPERTY(int viewportHeight WRITE setViewportHeight)
    Q_PROPERTY(int pageTheme WRITE setPageTheme NOTIFY pageThemeChanged)
    Q_PROPERTY(int pageCount READ pageCount NOTIFY loaded)
    Q_PROPERTY(QImage image READ image NOTIFY imageChanged)
    Q_PROPERTY(QString error READ error NOTIFY errorChanged)

 public:
    explicit PdfBookDocument(QObject *parent = nullptr);
    ~PdfBookDocument() override;

    Q_INVOKABLE void setSource(const QString &path);
    Q_INVOKABLE void setViewportWidth(int width);
    Q_INVOKABLE void setViewportHeight(int height);
    Q_INVOKABLE void setPageTheme(int theme);

    QImage image() const;
    QString error() const;

 signals:
    void sourceChanged();
    void loaded();
    void imageChanged();
    void errorChanged();
    void pageThemeChanged();

 protected:
    void onPageChanged() override;

 private:
    void renderCurrent();

#ifdef Q_OS_ANDROID
    QJniObject m_renderer{"org/absigami/app/AndroidBridge"};
#else
    QPdfDocument *m_doc = nullptr;
#endif
    QString m_source;
    int m_viewportWidth = 0;
    int m_viewportHeight = 0;
    int m_pageTheme = 0;
    QImage m_image;
    QString m_error;
};
