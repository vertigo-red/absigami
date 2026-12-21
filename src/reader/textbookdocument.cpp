// Copyright 2026 Markov Dmitry Mikhailovich

#include "textbookdocument.h"

#include "htmlutils.h"
#include "xhtmltohtml.h"

#include <KArchiveDirectory>
#include <KArchiveEntry>
#include <KArchiveFile>
#include <KZip>

#include <QChar>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QFont>
#include <QGuiApplication>
#include <QImageReader>
#include <QPalette>
#include <QPainter>
#include <QRegularExpression>
#include <QSet>
#include <QStandardPaths>
#include <QAbstractTextDocumentLayout>
#include <QTextBlock>
#include <QTextCursor>
#include <QTextDocument>
#include <QTextFragment>
#include <QTimer>
#include <QUrl>
#include <QUuid>
#include <QXmlStreamReader>

#include <functional>

namespace {

QString normalizePath(const QString &path) {
    QString p = QUrl::fromPercentEncoding(path.toUtf8());
    p.remove(QLatin1Char('\\'));
    const QStringList parts = p.split(QLatin1Char('/'));
    QStringList out;
    for (const QString &part : parts) {
        if (part.isEmpty() || part == QLatin1String("."))
            continue;
        if (part == QLatin1String("..")) {
            if (!out.isEmpty())
                out.removeLast();
            continue;
        }
        out.append(part);
    }
    return out.join(QLatin1Char('/'));
}

const KArchiveEntry *findEntry(const KArchiveDirectory *dir,
                               const QString &path) {
    if (!dir)
        return nullptr;
    const QString normalized = normalizePath(path);
    if (normalized.isEmpty())
        return nullptr;
    return dir->entry(normalized);
}

QString defaultCss() {
    return QStringLiteral(
        "body { margin: 0; }\n"
        "p { margin: 0 0 0.6em 0; text-align: justify; }\n"
        "div.poem { margin: 0.6em 0; font-style: italic; }\n"
        "div.verse { margin: 0 0 0.4em 0; }\n"
        "p.stanza { margin: 0 0 0.4em 0; }\n"
        "blockquote { margin: 0.6em 1em; font-style: italic; }\n"
        "div.annotation { font-size: 0.9em; font-style: italic; "
        "margin: 0.6em 0; }\n"
        "h2, h3 { margin: 0.7em 0 0.4em 0; }\n"
        "table { margin: 0.6em 0; border-collapse: collapse; }\n"
        "td, th { padding: 0.2em 0.5em; }\n");
}

void fb2Node(QXmlStreamReader &reader,
             const std::function<QString(const QString &)> &imgResolver,
             QString &out) {
    const QString tag = reader.name().toString();
    QString open;
    QString close;
    if (tag == QLatin1String("p")) {
        open = QStringLiteral("<p>");
        close = QStringLiteral("</p>");
    } else if (tag == QLatin1String("v")) {
        open = QStringLiteral("<div class=\"verse\">");
        close = QStringLiteral("</div>");
    } else if (tag == QLatin1String("title")) {
        open = QStringLiteral("<h2>");
        close = QStringLiteral("</h2>");
    } else if (tag == QLatin1String("subtitle")) {
        open = QStringLiteral("<h3>");
        close = QStringLiteral("</h3>");
    } else if (tag == QLatin1String("section")) {
        open = QStringLiteral("<div>");
        close = QStringLiteral("</div>");
    } else if (tag == QLatin1String("epigraph")
               || tag == QLatin1String("cite")) {
        open = QStringLiteral("<blockquote>");
        close = QStringLiteral("</blockquote>");
    } else if (tag == QLatin1String("poem")) {
        open = QStringLiteral("<div class=\"poem\">");
        close = QStringLiteral("</div>");
    } else if (tag == QLatin1String("stanza")) {
        open = QStringLiteral("<p class=\"stanza\">");
        close = QStringLiteral("</p>");
    } else if (tag == QLatin1String("empty-line")) {
        out += QStringLiteral("<br/>");
    } else if (tag == QLatin1String("table")) {
        open = QStringLiteral("<table>");
        close = QStringLiteral("</table>");
    } else if (tag == QLatin1String("tr")) {
        open = QStringLiteral("<tr>");
        close = QStringLiteral("</tr>");
    } else if (tag == QLatin1String("td") || tag == QLatin1String("th")) {
        open = QStringLiteral("<%1>").arg(tag);
        close = QStringLiteral("</%1>").arg(tag);
    } else if (tag == QLatin1String("annotation")) {
        open = QStringLiteral("<div class=\"annotation\">");
        close = QStringLiteral("</div>");
    } else if (tag == QLatin1String("strong")
               || tag == QLatin1String("b")) {
        open = QStringLiteral("<b>");
        close = QStringLiteral("</b>");
    } else if (tag == QLatin1String("emphasis")
               || tag == QLatin1String("i")) {
        open = QStringLiteral("<i>");
        close = QStringLiteral("</i>");
    } else if (tag == QLatin1String("u")) {
        open = QStringLiteral("<u>");
        close = QStringLiteral("</u>");
    } else if (tag == QLatin1String("strikethrough")) {
        open = QStringLiteral("<s>");
        close = QStringLiteral("</s>");
    } else if (tag == QLatin1String("sup") || tag == QLatin1String("sub")
               || tag == QLatin1String("code")) {
        open = QStringLiteral("<%1>").arg(tag);
        close = QStringLiteral("</%1>").arg(tag);
    } else if (tag == QLatin1String("a")) {
        open = QStringLiteral("<a href=\"%1\">").arg(
            escapeAttr(attrLocal(reader.attributes(),
                                 QStringLiteral("href"))));
        close = QStringLiteral("</a>");
    } else if (tag == QLatin1String("text-author")
               || tag == QLatin1String("date")) {
        open = QStringLiteral("<div>");
        close = QStringLiteral("</div>");
    } else if (tag == QLatin1String("image")) {
        const QString url = imgResolver(
            attrLocal(reader.attributes(), QStringLiteral("href")));
        if (!url.isEmpty())
            out += QStringLiteral("<img src=\"%1\"/>").arg(escapeAttr(url));
        while (reader.readNext() != QXmlStreamReader::EndElement) {
            if (reader.atEnd())
                return;
        }
        return;
    }

    if (open.isEmpty()) {
        // unknown or container tag: process children without a wrapper
        while (reader.readNext() != QXmlStreamReader::EndElement) {
            if (reader.atEnd())
                return;
            if (reader.isStartElement()) {
                fb2Node(reader, imgResolver, out);
            } else if ((reader.isCharacters()
                        || reader.isCDATA()) && !reader.isWhitespace()) {
                out += reader.text().toString().toHtmlEscaped();
            }
        }
        return;
    }

    out += open;
    while (reader.readNext() != QXmlStreamReader::EndElement) {
        if (reader.atEnd())
            return;
        if (reader.isStartElement()) {
            fb2Node(reader, imgResolver, out);
        } else if ((reader.isCharacters()
                    || reader.isCDATA()) && !reader.isWhitespace()) {
            out += reader.text().toString().toHtmlEscaped();
        }
    }
    out += close;
}

}  // namespace

TextBookDocument::TextBookDocument(QObject *parent)
    : BookDocumentBase(parent)
    , m_doc(new QTextDocument(this))
    , m_rsvpTimer(new QTimer(this)) {
    m_doc->setDefaultFont(QFont(QStringLiteral("Sans Serif"), m_fontSize));
    m_rsvpTimer->setSingleShot(true);
    connect(m_rsvpTimer, &QTimer::timeout, this, [this]() {
        if (!m_rsvpPlaying)
            return;
        if (m_rsvpIndex + 1 >= m_rsvpWords.size()) {
            m_rsvpPlaying = false;
            emit rsvpPlayingChanged();
            return;
        }
        setRsvpIndexInternal(m_rsvpIndex + 1);
        updateRsvpTimer();
    });
}

TextBookDocument::~TextBookDocument() {
    if (!m_tempDir.isEmpty()) {
        QDir dir(m_tempDir);
        if (dir.exists())
            dir.removeRecursively();
    }
}

bool TextBookDocument::maybeOpen() {
    if (m_source.isEmpty() || m_format.isEmpty() || m_openStarted)
        return m_ready;
    m_openStarted = true;
    const bool ok = m_format == QLatin1String("fb2")
        ? loadFb2() : loadEpub();
    if (!ok) {
        m_ready = false;
        m_openStarted = false;
        m_error = QStringLiteral("Cannot open book file");
        emit readyChanged();
        emit errorChanged();
        return false;
    }
    m_error.clear();
    emit errorChanged();
    relayout();
    rebuildRsvpWords();
    return true;
}

void TextBookDocument::setSource(const QString &path) {
    if (m_source == path)
        return;
    m_source = path;
    m_openStarted = false;
    m_ready = false;
    if (m_rsvpPlaying) {
        m_rsvpPlaying = false;
        emit rsvpPlayingChanged();
    }
    m_rsvpTimer->stop();
    m_rsvpWords.clear();
    m_rsvpIndex = 0;
    m_doc->clear();
    m_pageCount = 0;
    emit sourceChanged();
    emit readyChanged();
    emit rsvpWordsChanged();
    emit rsvpWordChanged();
    maybeOpen();
}

void TextBookDocument::setFormat(const QString &format) {
    const QString f = format.toLower();
    if (m_format == f)
        return;
    m_format = f;
    emit formatChanged();
    maybeOpen();
}

void TextBookDocument::setViewportWidth(int width) {
    if (m_viewportWidth == width)
        return;
    m_viewportWidth = width;
    relayout();
}

void TextBookDocument::setViewportHeight(int height) {
    if (m_viewportHeight == height)
        return;
    m_viewportHeight = height;
    relayout();
}

void TextBookDocument::setFontSize(qreal size) {
    size = qBound(6.0, size, 48.0);
    if (qFuzzyCompare(m_fontSize, size))
        return;
    m_fontSize = size;
    if (m_doc) {
        QFont font = m_doc->defaultFont();
        font.setPointSizeF(size);
        m_doc->setDefaultFont(font);
    }
    emit fontSizeChanged();
    relayout();
}

void TextBookDocument::setPageTheme(int theme) {
    theme = qBound(0, theme, 2);
    if (m_pageTheme == theme)
        return;
    m_pageTheme = theme;
    emit pageThemeChanged();
    emit imageChanged();
}

QImage TextBookDocument::renderPage(int page) const {
    if (!m_ready || !m_doc || page < 0 || page >= m_pageCount)
        return {};
    const int w = qMax(1, m_viewportWidth);
    const int h = qMax(1, m_viewportHeight);
    QColor background = Qt::white;
    QColor textColor = Qt::black;
    if (m_pageTheme == 1) {
        background = QGuiApplication::palette().color(QPalette::Base);
        textColor = QGuiApplication::palette().color(QPalette::Text);
    } else if (m_pageTheme == 2) {
        background = QColor(0xF5, 0xEF, 0xDE);
        textColor = QColor(0x3B, 0x3B, 0x3B);
    }
    QImage image(w, h, QImage::Format_ARGB32_Premultiplied);
    image.fill(background);
    QPainter painter(&image);
    painter.setRenderHint(QPainter::Antialiasing, true);
    painter.setRenderHint(QPainter::TextAntialiasing, true);
    QAbstractTextDocumentLayout::PaintContext ctx;
    ctx.palette.setColor(QPalette::Text, textColor);
    ctx.clip = QRectF(0, page * h, w, h);
    painter.translate(0, -page * h);
    m_doc->documentLayout()->draw(&painter, ctx);
    painter.end();
    return image;
}

qreal TextBookDocument::fontSize() const {
    return m_fontSize;
}

QImage TextBookDocument::image() const {
    return renderPage(m_currentPage);
}

bool TextBookDocument::isReady() const {
    return m_ready;
}

QString TextBookDocument::error() const {
    return m_error;
}

void TextBookDocument::onPageChanged() {
    emit imageChanged();
    if (!m_rsvpActive)
        syncRsvpToFraction();
}

void TextBookDocument::relayout() {
    if (!m_doc || m_viewportWidth <= 0 || m_viewportHeight <= 0)
        return;
    m_doc->setPageSize(QSizeF(m_viewportWidth, m_viewportHeight));
    fitImagesToPage();
    m_pageCount = qMax(1, m_doc->documentLayout()->pageCount());
    m_ready = true;
    emit layoutChanged();
    emit readyChanged();
    emit imageChanged();
    if (m_currentPage >= m_pageCount)
        setCurrentPage(m_pageCount - 1);
}

void TextBookDocument::fitImagesToPage() {
    if (!m_doc || m_viewportWidth <= 0 || m_viewportHeight <= 0)
        return;
    const qreal pageW = m_viewportWidth;
    const qreal pageH = m_viewportHeight;
    QVector<QPair<int, QTextImageFormat>> updates;
    for (QTextBlock block = m_doc->begin(); block.isValid();
         block = block.next()) {
        for (auto it = block.begin(); !it.atEnd(); ++it) {
            const QTextFragment fragment = it.fragment();
            const QTextCharFormat charFormat = fragment.charFormat();
            if (!charFormat.isImageFormat())
                continue;
            QTextImageFormat format = charFormat.toImageFormat();
            const QUrl url(format.name());
            if (!url.isLocalFile())
                continue;
            QImageReader reader(url.toLocalFile());
            reader.setAutoTransform(true);
            const QSize source = reader.size();
            if (source.width() <= 0 || source.height() <= 0)
                continue;
            qreal width = pageW;
            if (width * source.height() / source.width() > pageH)
                width = pageH * source.width() / source.height();
            if (qFuzzyCompare(format.width(), width))
                continue;
            // only the width is pinned, the height is derived from the
            // source aspect ratio, so later viewport changes never distort
            format.setWidth(width);
            updates.append(qMakePair(fragment.position(), format));
        }
    }
    for (const auto &update : updates) {
        QTextCursor cursor(m_doc);
        cursor.setPosition(update.first);
        cursor.movePosition(QTextCursor::NextCharacter,
                            QTextCursor::KeepAnchor);
        cursor.setCharFormat(update.second);
    }
}

void TextBookDocument::ensureTempDir() {
    if (!m_tempDir.isEmpty())
        return;
    m_tempDir = QStandardPaths::writableLocation(
        QStandardPaths::TempLocation)
        + QStringLiteral("/absigami-book-%1/")
              .arg(QUuid::createUuid().toString(QUuid::WithoutBraces));
    QDir().mkpath(m_tempDir);
}

QString TextBookDocument::extractImage(const KArchiveDirectory *root,
                                       const QString &entryPath) {
    if (m_imageCache.contains(entryPath))
        return m_imageCache.value(entryPath);
    const auto *file = root->file(normalizePath(entryPath));
    if (!file)
        return {};
    const QString suffix = QFileInfo(file->name()).suffix().toLower();
    static const QSet<QString> supported = {
        QStringLiteral("jpg"), QStringLiteral("jpeg"),
        QStringLiteral("png"), QStringLiteral("gif"),
        QStringLiteral("webp"), QStringLiteral("bmp"), QStringLiteral("svg")
    };
    if (!supported.contains(suffix))
        return {};
    const QByteArray data = file->data();
    const QString tempPath = QStringLiteral("%1img-%2.%3")
        .arg(m_tempDir).arg(m_imageCounter++).arg(suffix);
    QFile out(tempPath);
    if (!out.open(QIODevice::WriteOnly))
        return {};
    out.write(data);
    out.close();
    const QString url = QUrl::fromLocalFile(tempPath).toString();
    m_imageCache.insert(entryPath, url);
    return url;
}

QString TextBookDocument::resolveFb2Image(const QString &href) const {
    if (!href.startsWith(QLatin1Char('#')))
        return {};
    return m_fb2ImageCache.value(href.mid(1));
}

void TextBookDocument::rebuildRsvpWords() {
    m_rsvpWords.clear();
    if (m_doc) {
        const QString text = m_doc->toPlainText();
        static const QRegularExpression re(QStringLiteral("\\S+"));
        auto it = re.globalMatch(text);
        while (it.hasNext())
            m_rsvpWords.append(it.next().captured());
    }
    if (m_rsvpIndex >= m_rsvpWords.size())
        m_rsvpIndex = qMax(0, m_rsvpWords.size() - 1);
    emit rsvpWordsChanged();
    emit rsvpWordChanged();
    syncRsvpToFraction();
}

void TextBookDocument::syncRsvpToFraction() {
    if (m_rsvpWords.isEmpty())
        return;
    const int idx = qBound(0,
        static_cast<int>(qRound(fraction()
            * static_cast<double>(m_rsvpWords.size() - 1))),
        m_rsvpWords.size() - 1);
    setRsvpIndexInternal(idx);
}

void TextBookDocument::updateRsvpTimer() {
    if (!m_rsvpPlaying) {
        m_rsvpTimer->stop();
        return;
    }
    const int wpm = qBound(80, m_rsvpWpm, 900);
    const int interval = qMax(40, 60000 / wpm);
    m_rsvpTimer->start(interval);
}

void TextBookDocument::setRsvpIndexInternal(int index) {
    if (m_rsvpWords.isEmpty()) {
        if (m_rsvpIndex != 0) {
            m_rsvpIndex = 0;
            emit rsvpWordChanged();
        }
        return;
    }
    index = qBound(0, index, m_rsvpWords.size() - 1);
    if (m_rsvpIndex == index)
        return;
    m_rsvpIndex = index;
    emit rsvpWordChanged();
}

bool TextBookDocument::rsvpActive() const {
    return m_rsvpActive;
}

void TextBookDocument::setRsvpActive(bool active) {
    if (m_rsvpActive == active)
        return;
    m_rsvpActive = active;
    if (m_rsvpActive) {
        syncRsvpToFraction();
    } else {
        if (m_rsvpPlaying) {
            m_rsvpPlaying = false;
            emit rsvpPlayingChanged();
        }
        m_rsvpTimer->stop();
        goToFraction(rsvpFraction());
    }
    emit rsvpActiveChanged();
}

bool TextBookDocument::rsvpPlaying() const {
    return m_rsvpPlaying;
}

int TextBookDocument::rsvpWpm() const {
    return m_rsvpWpm;
}

void TextBookDocument::setRsvpWpm(int wpm) {
    wpm = qBound(80, wpm, 900);
    if (m_rsvpWpm == wpm)
        return;
    m_rsvpWpm = wpm;
    emit rsvpWpmChanged();
    if (m_rsvpPlaying)
        updateRsvpTimer();
}

QString TextBookDocument::rsvpWord() const {
    if (m_rsvpIndex < 0 || m_rsvpIndex >= m_rsvpWords.size())
        return QString();
    return m_rsvpWords.at(m_rsvpIndex);
}

int TextBookDocument::rsvpOrpIndex(const QString &word) const {
    if (word.isEmpty())
        return 0;

    // Standard Spritz-style ORP table, keyed on the number of letters/digits.
    const auto codePoints = word.toUcs4();
    int coreLength = 0;
    for (char32_t ch : codePoints) {
        if (QChar::isLetterOrNumber(ch))
            ++coreLength;
    }

    int pivotOrdinal = 0;
    if (coreLength >= 2 && coreLength <= 5)
        pivotOrdinal = 1;
    else if (coreLength >= 6 && coreLength <= 9)
        pivotOrdinal = 2;
    else if (coreLength >= 10 && coreLength <= 13)
        pivotOrdinal = 3;
    else if (coreLength >= 14)
        pivotOrdinal = 4;

    int seen = 0;
    int index = 0;
    for (char32_t ch : codePoints) {
        if (QChar::isLetterOrNumber(ch)) {
            if (seen == pivotOrdinal)
                return index;
            ++seen;
        }
        index += ch > 0xFFFF ? 2 : 1;
    }
    return 0;
}

QString TextBookDocument::rsvpPrefix() const {
    const QString word = rsvpWord();
    return word.left(rsvpOrpIndex(word));
}

QString TextBookDocument::rsvpPivot() const {
    const QString word = rsvpWord();
    const int index = rsvpOrpIndex(word);
    if (index >= word.size())
        return QString();
    const int length = word.at(index).isHighSurrogate() ? 2 : 1;
    return word.mid(index, length);
}

QString TextBookDocument::rsvpSuffix() const {
    const QString word = rsvpWord();
    const int index = rsvpOrpIndex(word);
    if (index >= word.size())
        return QString();
    const int length = word.at(index).isHighSurrogate() ? 2 : 1;
    return word.mid(index + length);
}

int TextBookDocument::rsvpIndex() const {
    return m_rsvpIndex;
}

int TextBookDocument::rsvpWordCount() const {
    return m_rsvpWords.size();
}

double TextBookDocument::rsvpFraction() const {
    if (m_rsvpWords.size() <= 1)
        return fraction();
    return static_cast<double>(m_rsvpIndex)
        / static_cast<double>(m_rsvpWords.size() - 1);
}

void TextBookDocument::setRsvpFraction(double fraction) {
    if (m_rsvpWords.isEmpty())
        return;
    fraction = qBound(0.0, fraction, 1.0);
    const int idx = qRound(fraction
        * static_cast<double>(m_rsvpWords.size() - 1));
    setRsvpIndexInternal(idx);
}

void TextBookDocument::rsvpPlay() {
    if (m_rsvpWords.isEmpty())
        return;
    if (m_rsvpIndex >= m_rsvpWords.size() - 1)
        setRsvpIndexInternal(0);
    if (m_rsvpPlaying)
        return;
    m_rsvpPlaying = true;
    emit rsvpPlayingChanged();
    updateRsvpTimer();
}

void TextBookDocument::rsvpPause() {
    if (!m_rsvpPlaying)
        return;
    m_rsvpPlaying = false;
    m_rsvpTimer->stop();
    emit rsvpPlayingChanged();
}

void TextBookDocument::rsvpToggle() {
    if (m_rsvpPlaying)
        rsvpPause();
    else
        rsvpPlay();
}

void TextBookDocument::rsvpNextWord() {
    rsvpPause();
    setRsvpIndexInternal(m_rsvpIndex + 1);
}

void TextBookDocument::rsvpPrevWord() {
    rsvpPause();
    setRsvpIndexInternal(m_rsvpIndex - 1);
}

bool TextBookDocument::loadEpub() {
    KZip zip(m_source);
    if (!zip.open(QIODevice::ReadOnly))
        return false;
    const KArchiveDirectory *root = zip.directory();
    if (!root)
        return false;
    ensureTempDir();

    const auto *container = static_cast<const KArchiveFile *>(
        findEntry(root, QStringLiteral("META-INF/container.xml")));
    if (!container)
        return false;
    QXmlStreamReader containerReader(container->data());
    QString opfPath;
    while (!containerReader.atEnd()) {
        containerReader.readNext();
        if (containerReader.isStartElement()
            && containerReader.name() == QLatin1String("rootfile")) {
            opfPath = containerReader.attributes()
                          .value(QStringLiteral("full-path")).toString();
            break;
        }
    }
    if (opfPath.isEmpty())
        return false;

    const auto *opf = static_cast<const KArchiveFile *>(
        findEntry(root, opfPath));
    if (!opf)
        return false;

    QHash<QString, QString> manifest;
    QHash<QString, QString> media;
    QStringList spine;
    QXmlStreamReader opfReader(opf->data());
    while (!opfReader.atEnd()) {
        opfReader.readNext();
        if (!opfReader.isStartElement())
            continue;
        const QString tag = opfReader.name().toString();
        if (tag == QLatin1String("item")) {
            const QString id = opfReader.attributes()
                                   .value(QStringLiteral("id")).toString();
            manifest.insert(id, opfReader.attributes()
                                   .value(QStringLiteral("href")).toString());
            media.insert(id, opfReader.attributes()
                                 .value(QStringLiteral("media-type"))
                                 .toString());
        } else if (tag == QLatin1String("itemref")) {
            const QString linear = opfReader.attributes()
                                       .value(QStringLiteral("linear"))
                                       .toString().toLower();
            if (linear != QLatin1String("no")) {
                spine.append(opfReader.attributes()
                                .value(QStringLiteral("idref")).toString());
            }
        }
    }

    QString opfDir = opfPath;
    const int slash = opfDir.lastIndexOf(QLatin1Char('/'));
    opfDir = slash >= 0 ? opfDir.left(slash + 1) : QString();

    QString html;
    for (const QString &idref : spine) {
        const QString href = manifest.value(idref);
        if (href.isEmpty())
            continue;
        const QString mediaType = media.value(idref);
        if (!mediaType.isEmpty()
            && !mediaType.contains(
                QStringLiteral("html"), Qt::CaseInsensitive)
            && !mediaType.contains(
                QStringLiteral("xml"), Qt::CaseInsensitive)) {
            continue;
        }
        const QString entryPath = opfDir + normalizePath(href);
        const auto *chapter = static_cast<const KArchiveFile *>(
            findEntry(root, entryPath));
        if (!chapter)
            continue;
        QString chapterDir = entryPath;
        const int chapterSlash = chapterDir.lastIndexOf(QLatin1Char('/'));
        chapterDir = chapterSlash >= 0
            ? chapterDir.left(chapterSlash + 1) : QString();
        const HrefResolver resolver =
            [this, root, chapterDir](const QString &href) {
                return extractImage(root, normalizePath(chapterDir + href));
            };
        html += xhtmlToHtml(
            QString::fromUtf8(chapter->data()), resolver);
        html += QStringLiteral("<br/>");
    }

    zip.close();
    if (html.trimmed().isEmpty())
        return false;
    m_doc->setDefaultStyleSheet(defaultCss());
    m_doc->setHtml(html);
    return true;
}

bool TextBookDocument::loadFb2() {
    QFile file(m_source);
    if (!file.open(QIODevice::ReadOnly))
        return false;
    const QByteArray data = file.readAll();
    file.close();
    ensureTempDir();

    QXmlStreamReader binaryReader(data);
    while (!binaryReader.atEnd()) {
        binaryReader.readNext();
        if (!binaryReader.isStartElement())
            continue;
        if (binaryReader.name() != QLatin1String("binary"))
            continue;
        const QString id = binaryReader.attributes()
                               .value(QStringLiteral("id")).toString();
        const QString contentType = binaryReader.attributes()
                                        .value(QStringLiteral("content-type"))
                                        .toString();
        QString suffix = QStringLiteral("png");
        if (contentType.contains(QStringLiteral("jpeg")))
            suffix = QStringLiteral("jpg");
        else if (contentType.contains(QStringLiteral("gif")))
            suffix = QStringLiteral("gif");
        else if (contentType.contains(QStringLiteral("webp")))
            suffix = QStringLiteral("webp");
        else if (contentType.contains(QStringLiteral("bmp")))
            suffix = QStringLiteral("bmp");
        QString b64;
        while (binaryReader.readNext() != QXmlStreamReader::EndElement) {
            if (binaryReader.atEnd())
                break;
            if (binaryReader.isCharacters() || binaryReader.isCDATA())
                b64 += binaryReader.text();
        }
        const QByteArray imageData =
            QByteArray::fromBase64(b64.toLatin1());
        const QString tempPath = QStringLiteral("%1img-%2.%3")
            .arg(m_tempDir).arg(m_imageCounter++).arg(suffix);
        QFile out(tempPath);
        if (out.open(QIODevice::WriteOnly)) {
            out.write(imageData);
            out.close();
            m_fb2ImageCache.insert(
                id, QUrl::fromLocalFile(tempPath).toString());
        }
    }

    QString html;
    QXmlStreamReader reader(data);
    while (!reader.atEnd()) {
        reader.readNext();
        if (!reader.isStartElement())
            continue;
        if (reader.name() == QLatin1String("body")) {
            fb2Node(reader, [this](const QString &href) {
                return resolveFb2Image(href);
            }, html);
            break;
        }
    }
    if (html.trimmed().isEmpty())
        return false;
    m_doc->setDefaultStyleSheet(defaultCss());
    m_doc->setHtml(html);
    return true;
}
