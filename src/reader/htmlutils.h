// Copyright 2026 Markov Dmitry Mikhailovich

#pragma once

#include <QString>
#include <QXmlStreamReader>

inline QString escapeAttr(const QString &value) {
    QString out = value;
    out.replace(QLatin1Char('&'), QStringLiteral("&amp;"));
    out.replace(QLatin1Char('"'), QStringLiteral("&quot;"));
    out.replace(QLatin1Char('<'), QStringLiteral("&lt;"));
    out.replace(QLatin1Char('>'), QStringLiteral("&gt;"));
    return out;
}

inline QString attrLocal(const QXmlStreamAttributes &attrs,
                         const QString &name) {
    for (const auto &attr : attrs) {
        if (attr.name() == name)
            return attr.value().toString();
    }
    return {};
}
