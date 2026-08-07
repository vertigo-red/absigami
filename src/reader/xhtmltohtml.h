// Copyright 2026 Markov Dmitry Mikhailovich

#pragma once

#include <QString>

#include <functional>

using HrefResolver = std::function<QString(const QString &href)>;

// Converts an XHTML chapter to the HTML subset understood by QTextDocument.
// The given resolver maps an href (relative to the chapter) to a local
// file:// URL used as the <img> source. Returns an empty string for images
// that cannot be resolved.
QString xhtmlToHtml(const QString &xml, const HrefResolver &hrefResolver);
