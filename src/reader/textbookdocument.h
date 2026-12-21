// Copyright 2026 Markov Dmitry Mikhailovich

#pragma once

#include "bookdocumentbase.h"

#include <QHash>
#include <QImage>
#include <QString>
#include <QVector>

class QTextDocument;
class QTimer;
class KArchiveDirectory;

class TextBookDocument : public BookDocumentBase {
    Q_OBJECT
    Q_PROPERTY(QString source WRITE setSource NOTIFY sourceChanged)
    Q_PROPERTY(QString format WRITE setFormat NOTIFY formatChanged)
    Q_PROPERTY(int viewportWidth WRITE setViewportWidth)
    Q_PROPERTY(int viewportHeight WRITE setViewportHeight)
    Q_PROPERTY(int pageCount READ pageCount NOTIFY layoutChanged)
    Q_PROPERTY(qreal fontSize READ fontSize WRITE setFontSize
               NOTIFY fontSizeChanged)
    Q_PROPERTY(int pageTheme WRITE setPageTheme NOTIFY pageThemeChanged)
    Q_PROPERTY(QImage image READ image NOTIFY imageChanged)
    Q_PROPERTY(bool ready READ isReady NOTIFY readyChanged)
    Q_PROPERTY(QString error READ error NOTIFY errorChanged)
    Q_PROPERTY(bool rsvpActive READ rsvpActive WRITE setRsvpActive
               NOTIFY rsvpActiveChanged)
    Q_PROPERTY(bool rsvpPlaying READ rsvpPlaying NOTIFY rsvpPlayingChanged)
    Q_PROPERTY(int rsvpWpm READ rsvpWpm WRITE setRsvpWpm
               NOTIFY rsvpWpmChanged)
    Q_PROPERTY(QString rsvpWord READ rsvpWord NOTIFY rsvpWordChanged)
    Q_PROPERTY(QString rsvpPrefix READ rsvpPrefix NOTIFY rsvpWordChanged)
    Q_PROPERTY(QString rsvpPivot READ rsvpPivot NOTIFY rsvpWordChanged)
    Q_PROPERTY(QString rsvpSuffix READ rsvpSuffix NOTIFY rsvpWordChanged)
    Q_PROPERTY(int rsvpIndex READ rsvpIndex NOTIFY rsvpWordChanged)
    Q_PROPERTY(int rsvpWordCount READ rsvpWordCount NOTIFY rsvpWordsChanged)
    Q_PROPERTY(double rsvpFraction READ rsvpFraction WRITE setRsvpFraction
               NOTIFY rsvpWordChanged)

 public:
    explicit TextBookDocument(QObject *parent = nullptr);
    ~TextBookDocument() override;

    Q_INVOKABLE void setSource(const QString &path);
    Q_INVOKABLE void setFormat(const QString &format);
    Q_INVOKABLE void setViewportWidth(int width);
    Q_INVOKABLE void setViewportHeight(int height);
    Q_INVOKABLE void setFontSize(qreal size);
    Q_INVOKABLE void setPageTheme(int theme);
    Q_INVOKABLE QImage renderPage(int page) const;
    Q_INVOKABLE void setRsvpActive(bool active);
    Q_INVOKABLE void setRsvpWpm(int wpm);
    Q_INVOKABLE void setRsvpFraction(double fraction);
    Q_INVOKABLE void rsvpPlay();
    Q_INVOKABLE void rsvpPause();
    Q_INVOKABLE void rsvpToggle();
    Q_INVOKABLE void rsvpNextWord();
    Q_INVOKABLE void rsvpPrevWord();

    qreal fontSize() const;
    bool isReady() const;
    QString error() const;
    QImage image() const;
    bool rsvpActive() const;
    bool rsvpPlaying() const;
    int rsvpWpm() const;
    QString rsvpWord() const;
    QString rsvpPrefix() const;
    QString rsvpPivot() const;
    QString rsvpSuffix() const;
    int rsvpIndex() const;
    int rsvpWordCount() const;
    double rsvpFraction() const;

 signals:
    void sourceChanged();
    void formatChanged();
    void layoutChanged();
    void fontSizeChanged();
    void pageThemeChanged();
    void readyChanged();
    void errorChanged();
    void imageChanged();
    void rsvpActiveChanged();
    void rsvpPlayingChanged();
    void rsvpWpmChanged();
    void rsvpWordChanged();
    void rsvpWordsChanged();

 protected:
    void onPageChanged() override;

 private:
    bool maybeOpen();
    bool loadEpub();
    bool loadFb2();
    void relayout();
    void fitImagesToPage();
    void ensureTempDir();
    QString extractImage(const KArchiveDirectory *root,
                         const QString &entryPath);
    QString resolveFb2Image(const QString &href) const;
    void rebuildRsvpWords();
    void syncRsvpToFraction();
    void updateRsvpTimer();
    void setRsvpIndexInternal(int index);
    int rsvpOrpIndex(const QString &word) const;

    QTextDocument *m_doc = nullptr;
    QTimer *m_rsvpTimer = nullptr;
    QString m_source;
    QString m_format;
    int m_viewportWidth = 0;
    int m_viewportHeight = 0;
    qreal m_fontSize = 11.0;
    int m_pageTheme = 0;
    bool m_ready = false;
    bool m_openStarted = false;
    QString m_error;
    QString m_tempDir;
    int m_imageCounter = 0;
    QHash<QString, QString> m_imageCache;
    QHash<QString, QString> m_fb2ImageCache;
    QVector<QString> m_rsvpWords;
    bool m_rsvpActive = false;
    bool m_rsvpPlaying = false;
    int m_rsvpWpm = 250;
    int m_rsvpIndex = 0;
};
