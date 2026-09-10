.pragma library

function stripSeriesNumber(name) {
    return name.replace(/\s*#[\w.,]+\s*$/, "")
}

function extractSeriesName(item) {
    var metadata = (item.media || {}).metadata || {}
    var sn = metadata.seriesName
    if (typeof sn === "string" && sn.length > 0)
        return stripSeriesNumber(sn)
    var series = metadata.series
    if (typeof series === "object" && series !== null) {
        if (Array.isArray(series)) {
            if (series.length > 0) {
                var entry = series[0]
                if (typeof entry === "object" && entry)
                    return stripSeriesNumber(entry.name || "")
                if (typeof entry === "string")
                    return stripSeriesNumber(entry)
            }
        } else {
            var name = series.name || series.Name || series.title || series.Title || ""
            if (name)
                return stripSeriesNumber(name)
        }
    }
    return ""
}

function extractSeriesNumber(item) {
    var metadata = (item.media || {}).metadata || {}
    var raw = metadata.seriesName
    if (typeof raw !== "string" || raw.length === 0) {
        var series = metadata.series
        if (Array.isArray(series) && series.length > 0) {
            var entry = series[0]
            raw = (typeof entry === "object" && entry) ? (entry.name || "") : (typeof entry === "string" ? entry : "")
        } else if (typeof series === "object" && series !== null) {
            raw = series.name || series.Name || series.title || series.Title || ""
        }
    }
    var m = raw.match(/#[\w.,]+\s*$/)
    return m ? m[0].trim() : ""
}

function seriesNumberCompare(a, b) {
    var na = extractSeriesNumber(a)
    var nb = extractSeriesNumber(b)
    var ma = na.match(/#(\d+)([\w.,]*)$/)
    var mb = nb.match(/#(\d+)([\w.,]*)$/)
    var numA = ma ? parseInt(ma[1], 10) : 0
    var numB = mb ? parseInt(mb[1], 10) : 0
    if (numA !== numB) return numA - numB
    var sufA = ma ? (ma[2] || "") : ""
    var sufB = mb ? (mb[2] || "") : ""
    if (sufA < sufB) return -1
    if (sufA > sufB) return 1
    return 0
}

function extractAuthorName(item) {
    var metadata = (item.media || {}).metadata || {}
    var an = metadata.authorName || ""
    if (!an) {
        var authors = metadata.authors || []
        an = authors.length > 0 ? authors[0].name || "" : ""
    }
    return an
}

function isEbook(item) {
    var media = item.media || {}
    var ebookFiles = media.ebookFiles || []
    if (ebookFiles.length > 0)
        return true
    var ebookFile = media.ebookFile
    if (ebookFile !== undefined && ebookFile !== null)
        return true
    var ebookFormat = media.ebookFormat
    return typeof ebookFormat === "string" && ebookFormat.length > 0
}

function isFinished(item, progressMap) {
    var p = progressMap && progressMap[item.id]
    if (!p || Object.keys(p).length === 0)
        p = item.userMediaProgress
    if (!p || Object.keys(p).length === 0)
        p = ((item.media || {}).progress || {})
    if (!p || Object.keys(p).length === 0)
        return false
    if (p.isFinished === true)
        return true
    if (isEbook(item))
        return progressFraction(p, true) >= 1.0
    var current = p.currentTime || 0
    var duration = p.duration || 0
    if (duration > 0 && current >= duration - 5)
        return true
    return (p.progress || 0) >= 1.0
}

function itemTrackCount(item) {
    var media = item.media || {}
    if (isEbook(item)) {
        var ebookFiles = media.ebookFiles || []
        return ebookFiles.length || 1
    }
    var audioFiles = media.audioFiles || []
    return audioFiles.length || 1
}

function safeFileName(name) {
    if (!name) return "file"
    name = String(name).replace(/[\\/:*?"<>|]/g, "_").trim()
    if (name.length === 0) return "file"
    if (name === "." || name === "..") return "file"
    return name
}

function formatBytes(bytes) {
    if (!bytes || bytes <= 0) return "0 B"
    var units = ["B", "KB", "MB", "GB"]
    var i = 0
    while (bytes >= 1024 && i < units.length - 1) {
        bytes /= 1024
        i++
    }
    return (i === 0 ? Math.round(bytes) : bytes.toFixed(1)) + " " + units[i]
}

function formatDuration(secs) {
    if (!secs || secs <= 0) return "0:00"
    var h = Math.floor(secs / 3600)
    var m = Math.floor((secs % 3600) / 60)
    var s = Math.floor(secs % 60)
    if (h > 0)
        return h + ":" + (m < 10 ? "0" : "") + m + ":" + (s < 10 ? "0" : "") + s
    return m + ":" + (s < 10 ? "0" : "") + s
}

function formatDurationMs(ms) {
    return formatDuration(ms / 1000)
}

function progressFraction(p, ebook) {
    if (ebook) {
        if (p.currentPage !== undefined && p.totalPages)
            return p.currentPage / p.totalPages
        if (p.ebookProgress > 0)
            return p.ebookProgress
        if (p.progress > 0)
            return p.progress
        return p.currentTime || 0
    }
    return p.progress || (p.currentTime / (p.duration || 1)) || 0
}

function progressInfo(item, progressMap) {
    var p = progressMap && progressMap[item.id]
    if (!p || Object.keys(p).length === 0)
        p = item.userMediaProgress
    if (!p || Object.keys(p).length === 0)
        p = ((item.media || {}).progress || {})
    var media = item.media || {}
    if (isEbook(item)) {
        var fraction = progressFraction(p, true)
        return {
            progressDuration: 1,
            progressPages: 100,
            progressText: Math.round(fraction * 100) + "%"
        }
    }
    var current = p.currentTime || 0
    var duration = p.duration || media.duration || 0
    return {
        progressDuration: duration,
        progressPages: 0,
        progressText: formatDuration(current) + " / " + formatDuration(duration)
    }
}
