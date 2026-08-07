// Copyright 2026 Markov Dmitry Mikhailovich

#include "xhtmltohtml.h"

#include <QSet>
#include <QXmlStreamReader>

namespace {

QString attrLocal(const QXmlStreamAttributes &attrs,
                  const QString &name) {
    for (const auto &attr : attrs) {
        if (attr.name() == name)
            return attr.value().toString();
    }
    return {};
}

QString escapeAttr(const QString &value) {
    QString out = value;
    out.replace(QLatin1Char('&'), QStringLiteral("&amp;"));
    out.replace(QLatin1Char('"'), QStringLiteral("&quot;"));
    out.replace(QLatin1Char('<'), QStringLiteral("&lt;"));
    out.replace(QLatin1Char('>'), QStringLiteral("&gt;"));
    return out;
}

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

QString buildAttrs(const QXmlStreamAttributes &attrs,
                   const QString &tag,
                   const HrefResolver &resolver) {
    QString out;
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

    if (tag == QStringLiteral("img")) {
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
