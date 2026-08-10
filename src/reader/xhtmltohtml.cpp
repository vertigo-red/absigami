// Copyright 2026 Markov Dmitry Mikhailovich

#include "xhtmltohtml.h"
#include "htmlutils.h"

#include <QSet>
#include <QXmlStreamReader>

namespace {

const QSet<QString> &allowedTags() {
    static const QSet<QString> tags = {
        QStringLiteral("p"), QStringLiteral("div"), QStringLiteral("span"),
        QStringLiteral("h1"), QStringLiteral("h2"), QStringLiteral("h3"),
        QStringLiteral("h4"), QStringLiteral("h5"), QStringLiteral("h6"),
        QStringLiteral("ul"), QStringLiteral("ol"), QStringLiteral("li"),
        QStringLiteral("dl"), QStringLiteral("dt"), QStringLiteral("dd"),
        QStringLiteral("blockquote"), QStringLiteral("pre"),
        QStringLiteral("table"), QStringLiteral("thead"),
        QStringLiteral("tbody"), QStringLiteral("tfoot"),
        QStringLiteral("tr"), QStringLiteral("td"), QStringLiteral("th"),
        QStringLiteral("caption"),
        QStringLiteral("b"), QStringLiteral("strong"), QStringLiteral("i"),
        QStringLiteral("em"), QStringLiteral("u"), QStringLiteral("s"),
        QStringLiteral("sub"), QStringLiteral("sup"),
        QStringLiteral("small"), QStringLiteral("big"), QStringLiteral("code"),
        QStringLiteral("br"), QStringLiteral("hr"),
        QStringLiteral("a"), QStringLiteral("img"),
        QStringLiteral("section"), QStringLiteral("article"),
        QStringLiteral("header"), QStringLiteral("footer"),
        QStringLiteral("main"), QStringLiteral("aside"), QStringLiteral("nav")
    };
    return tags;
}

bool isVoidTag(const QString &tag) {
    return tag == QStringLiteral("br")
        || tag == QStringLiteral("hr")
        || tag == QStringLiteral("img");
}

bool isMetadataTag(const QString &tag) {
    return tag == QStringLiteral("head")
        || tag == QStringLiteral("title")
        || tag == QStringLiteral("style")
        || tag == QStringLiteral("script")
        || tag == QStringLiteral("link")
        || tag == QStringLiteral("meta")
        || tag == QStringLiteral("base");
}

QString buildAttrs(const QXmlStreamAttributes &attrs,
                   const QString &tag,
                   const HrefResolver &resolver) {
    QString out;
    if (tag == QStringLiteral("img")) {
        // QTextDocument cannot parse percentage width/height on <img> and
        // falls back to a degenerate size, so percentage dimensions are
        // dropped; fixed pixel dimensions are kept.
        const QString width = attrLocal(attrs, QStringLiteral("width"));
        if (!width.isEmpty() && !width.contains(QLatin1Char('%')))
            out += QStringLiteral(" width=\"%1\"").arg(escapeAttr(width));
        const QString height = attrLocal(attrs, QStringLiteral("height"));
        if (!height.isEmpty() && !height.contains(QLatin1Char('%')))
            out += QStringLiteral(" height=\"%1\"").arg(escapeAttr(height));
        // clamp wide images to the page width, keeping the aspect ratio
        QString style = attrLocal(attrs, QStringLiteral("style"));
        if (!style.isEmpty())
            style += QLatin1Char(';');
        style += QStringLiteral("max-width:100%");
        out += QStringLiteral(" style=\"%1\"").arg(escapeAttr(style));
    } else {
        const QStringList passthrough = {
            QStringLiteral("style"), QStringLiteral("align"),
            QStringLiteral("width"), QStringLiteral("height"),
            QStringLiteral("title"), QStringLiteral("colspan"),
            QStringLiteral("rowspan"), QStringLiteral("alt")
        };
        for (const QString &name : passthrough) {
            const QString value = attrLocal(attrs, name);
            if (!value.isEmpty())
                out += QStringLiteral(" %1=\"%2\"").arg(
                    name, escapeAttr(value));
        }
    }
    if (tag == QStringLiteral("a")) {
        const QString href = attrLocal(attrs, QStringLiteral("href"));
        if (!href.isEmpty()) {
            out += QStringLiteral(" href=\"%1\"").arg(escapeAttr(href));
        }
        const QString name = attrLocal(attrs, QStringLiteral("name"));
        if (!name.isEmpty()) {
            out += QStringLiteral(" name=\"%1\"").arg(escapeAttr(name));
        }
    } else if (tag == QStringLiteral("img")) {
        const QString href = attrLocal(attrs, QStringLiteral("src"));
        if (!href.isEmpty()) {
            const QString url = resolver(href);
            if (url.isEmpty()) {
                return QStringLiteral("__SKIP__");
            }
            out += QStringLiteral(" src=\"%1\"").arg(escapeAttr(url));
        }
    }
    return out;
}

QString mappedTag(const QString &tag) {
    if (tag == QStringLiteral("section")
        || tag == QStringLiteral("article")
        || tag == QStringLiteral("header")
        || tag == QStringLiteral("footer")
        || tag == QStringLiteral("main")
        || tag == QStringLiteral("aside")
        || tag == QStringLiteral("nav")) {
        return QStringLiteral("div");
    }
    return tag;
}

void convertNode(QXmlStreamReader &reader,
                 const HrefResolver &resolver,
                 QString &out) {
    const QString tag = reader.name().toString();
    const QString mapped = mappedTag(tag);
    const bool skip = !allowedTags().contains(tag);

    if (isMetadataTag(tag)) {
        // <head>, <title>, <style>, ... contain no visible content, so the
        // whole subtree is skipped instead of leaking as plain text.
        while (reader.readNext() != QXmlStreamReader::EndElement) {
            if (reader.atEnd())
                return;
        }
        return;
    }
    if (tag == QStringLiteral("image")) {
        // Raster reference inside <svg>, e.g.
        // <svg><image xlink:href="../Images/cover.jpg"/></svg>.
        // QTextDocument does not support SVG, so the referenced raster is
        // emitted directly as an <img>.
        const QString href = attrLocal(
            reader.attributes(), QStringLiteral("href"));
        const QString url = href.isEmpty() ? QString() : resolver(href);
        if (!url.isEmpty())
            out += QStringLiteral(
                "<img style=\"max-width:100%\" src=\"%1\"/>")
                .arg(escapeAttr(url));
        while (reader.readNext() != QXmlStreamReader::EndElement) {
            if (reader.atEnd())
                return;
        }
        return;
    } else if (tag == QStringLiteral("img")) {
        const QString attrs = buildAttrs(
            reader.attributes(), tag, resolver);
        if (!attrs.isEmpty()) {
            out += QStringLiteral("<img%1/>").arg(attrs);
        }
    } else if (!skip && !isVoidTag(tag)) {
        const QString attrs = buildAttrs(
            reader.attributes(), mapped, resolver);
        out += QStringLiteral("<%1%2>").arg(mapped, attrs);
        while (reader.readNext() != QXmlStreamReader::EndElement) {
            if (reader.atEnd())
                return;
            if (reader.isStartElement()) {
                convertNode(reader, resolver, out);
            } else if ((reader.isCharacters()
                        || reader.isCDATA()) && !reader.isWhitespace()) {
                out += reader.text().toString().toHtmlEscaped();
            }
        }
        out += QStringLiteral("</%1>").arg(mapped);
    } else if (!skip && isVoidTag(tag)) {
        out += QStringLiteral("<%1/>").arg(mapped);
        // consume until the end element of this void tag
        while (reader.readNext() != QXmlStreamReader::EndElement) {
            if (reader.atEnd())
                return;
        }
    } else {
        // unknown tag: keep processing children but drop the tag itself
        while (reader.readNext() != QXmlStreamReader::EndElement) {
            if (reader.atEnd())
                return;
            if (reader.isStartElement()) {
                convertNode(reader, resolver, out);
            } else if ((reader.isCharacters()
                        || reader.isCDATA()) && !reader.isWhitespace()) {
                out += reader.text().toString().toHtmlEscaped();
            }
        }
    }
}

}  // namespace

QString xhtmlToHtml(const QString &xml, const HrefResolver &hrefResolver) {
    QXmlStreamReader reader(xml);
    QString out;
    while (!reader.atEnd()) {
        reader.readNext();
        if (reader.isStartElement()) {
            convertNode(reader, hrefResolver, out);
        } else if ((reader.isCharacters()
                    || reader.isCDATA()) && !reader.isWhitespace()) {
            out += reader.text().toString().toHtmlEscaped();
        }
    }
    return out;
}
