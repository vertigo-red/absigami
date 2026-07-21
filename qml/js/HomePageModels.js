.pragma library

function _fmtDur(secs) {
    if (!secs || secs <= 0) return "0:00"
    var h = Math.floor(secs / 3600)
    var m = Math.floor((secs % 3600) / 60)
    var s = Math.floor(secs % 60)
    if (h > 0)
        return h + ":" + (m < 10 ? "0" : "") + m + ":" + (s < 10 ? "0" : "") + s
    return m + ":" + (s < 10 ? "0" : "") + s
}

function isBookStarted(item, progressMap) {
    var p = progressMap[item.id]
    if (!p)
        p = item.userMediaProgress
    if (!p)
        p = ((item.media || {}).progress || {})
    var isEbook = !!(item.media && item.media.ebookFiles && item.media.ebookFiles.length > 0)
        || !!(item.media && item.media.ebookFile)
        || typeof (item.media && item.media.ebookFormat) === "string"
    if (isEbook)
        return ((p.currentPage || 0) > 0 || (p.currentTime || 0) > 0 || (p.ebookProgress || 0) > 0 || (p.progress || 0) > 0) && p.isFinished !== true
    return (p.currentTime || 0) > 0 && p.isFinished !== true
}

function buildProgressMap(progressList) {
    var pm = {}
    for (var i = 0; i < progressList.length; ++i) {
        var pp = progressList[i]
        if (pp.libraryItemId)
            pm[pp.libraryItemId] = pp
    }
    return pm
}

function rebuildModelsData(allItems, progressMap, personalizedEntities) {
    var bookEntries = []
    var seriesMap = {}
    var authorMap = {}
    var narratorMap = {}
    var inProgressSeriesMap = {}
    var inProgressBooks = []
    var hasAudiobooks = false

    for (var i = 0; i < allItems.length; ++i) {
        var item = allItems[i]
        var media = item.media || {}
        var metadata = media.metadata || {}

        if (!hasAudiobooks && Array.isArray(media.audioFiles) && media.audioFiles.length > 0)
            hasAudiobooks = true

        var itemIsEbook = !!(media.ebookFiles && media.ebookFiles.length > 0)
            || !!(media.ebookFile)
            || typeof media.ebookFormat === "string"
        var sn = ""
        if (metadata.seriesName)
            sn = metadata.seriesName.replace(/\s*#[\w.,]+\s*$/, "")
        else if (metadata.series) {
            if (Array.isArray(metadata.series) && metadata.series.length > 0) {
                var seriesEntry = metadata.series[0]
                if (typeof seriesEntry === "object" && seriesEntry)
                    sn = (seriesEntry.name || "").replace(/\s*#[\w.,]+\s*$/, "")
            } else if (typeof metadata.series === "object" && metadata.series !== null) {
                sn = (metadata.series.name || metadata.series.Name || metadata.series.title || metadata.series.Title || "").replace(/\s*#[\w.,]+\s*$/, "")
            }
        }

        var p = progressMap[item.id]
        if (!p)
            p = item.userMediaProgress
        if (!p)
            p = ((item.media || {}).progress || {})

        var progressCurrent = 0
        var progressDuration = 0
        var progressText = ""
        var progressCurrentPage = 0
        var progressTotalPages = 0

        if (itemIsEbook) {
            var fraction
            if (p.currentPage !== undefined && p.totalPages)
                fraction = p.currentPage / p.totalPages
            else if (p.ebookProgress > 0)
                fraction = p.ebookProgress
            else if (p.progress > 0)
                fraction = p.progress
            else
                fraction = p.currentTime || 0
            progressCurrent = fraction
            progressDuration = 1
            progressCurrentPage = Math.round(fraction * 100)
            progressTotalPages = 100
            progressText = Math.round(fraction * 100) + "%"
        } else {
            progressCurrent = p.currentTime || 0
            progressDuration = p.duration || media.duration || 0
            progressText = _fmtDur(progressCurrent) + " / " + _fmtDur(progressDuration)
        }

        var an = ""
        if (metadata.authorName)
            an = metadata.authorName
        else if (metadata.authors && metadata.authors.length > 0)
            an = metadata.authors[0].name || ""

        var trkCount = itemIsEbook ? 1
            : ((media.audioFiles || []).length || 1)

        bookEntries.push({
            id: item.id,
            name: metadata.title || item.id,
            author: an,
            seriesName: sn,
            isEbook: itemIsEbook,
            trackCount: trkCount,
            progressCurrent: progressCurrent,
            progressDuration: progressDuration,
            progressCurrentPage: progressCurrentPage,
            progressTotalPages: progressTotalPages,
            progressPages: progressTotalPages || 0,
            progressText: progressText
        })

        if (sn) {
            if (!seriesMap[sn])
                seriesMap[sn] = { name: sn, count: 0 }
            seriesMap[sn].count++
        }

        if (an) {
            if (!authorMap[an])
                authorMap[an] = { name: an, count: 0 }
            authorMap[an].count++
        }

        var nn = metadata.narratorName || ""
        if (nn) {
            if (!narratorMap[nn])
                narratorMap[nn] = { name: nn, count: 0 }
            narratorMap[nn].count++
        }

        if (isBookStarted(item, progressMap)) {
            inProgressBooks.push({
                id: item.id,
                name: metadata.title || item.id,
                author: an,
                seriesName: sn,
                isEbook: itemIsEbook,
                trackCount: trkCount,
                progressCurrent: progressCurrent,
                progressDuration: progressDuration,
                progressCurrentPage: progressCurrentPage,
                progressTotalPages: progressTotalPages,
                progressPages: progressTotalPages || 0,
                progressText: progressText
            })
        }

        if (sn) {
            if (!inProgressSeriesMap[sn])
                inProgressSeriesMap[sn] = { name: sn, count: 0, startedCount: 0, inProgressCount: 0 }
            var hasStarted = itemIsEbook
                ? ((p.currentPage || 0) > 0 || (p.currentTime || 0) > 0 || (p.ebookProgress || 0) > 0 || (p.progress || 0) > 0)
                : (p.currentTime || 0) > 0
            if (hasStarted)
                inProgressSeriesMap[sn].startedCount++
            if (isBookStarted(item, progressMap))
                inProgressSeriesMap[sn].inProgressCount++
            inProgressSeriesMap[sn].count++
        }
    }

    bookEntries.sort(function(a, b) { return a.name.localeCompare(b.name) })

    var seriesEntries = []
    for (var sk in seriesMap)
        seriesEntries.push(seriesMap[sk])
    seriesEntries.sort(function(a, b) { return a.name.localeCompare(b.name) })

    var authorEntries = []
    for (var ak in authorMap)
        authorEntries.push(authorMap[ak])
    authorEntries.sort(function(a, b) { return a.name.localeCompare(b.name) })

    var narratorEntries = []
    for (var nk in narratorMap)
        narratorEntries.push(narratorMap[nk])
    narratorEntries.sort(function(a, b) { return a.name.localeCompare(b.name) })

    var inProgressSeriesEntries = []
    for (var psk in inProgressSeriesMap) {
        var ps = inProgressSeriesMap[psk]
        if (ps.inProgressCount > 0 || (ps.startedCount > 0 && ps.startedCount < ps.count))
            inProgressSeriesEntries.push({ name: ps.name, count: ps.count, startedCount: ps.startedCount })
    }

    if (personalizedEntities && personalizedEntities.length > 0) {
        var existingIds = {}
        for (var ei = 0; ei < inProgressBooks.length; ++ei)
            existingIds[inProgressBooks[ei].id] = true
        for (var pi = 0; pi < personalizedEntities.length; ++pi) {
            var pe = personalizedEntities[pi]
            if (existingIds[pe.id]) continue
            var ent = pe.item
            var prog = progressMap[pe.id] || ent.userMediaProgress || ent.mediaProgress
            if (!prog) continue
            var ie = !!(ent.media && ent.media.ebookFiles && ent.media.ebookFiles.length > 0)
                || !!(ent.media && ent.media.ebookFile)
                || typeof (ent.media && ent.media.ebookFormat) === "string"
            var isStarted = ie
                ? ((prog.currentPage || 0) > 0 || (prog.currentTime || 0) > 0 || (prog.ebookProgress || 0) > 0 || (prog.progress || 0) > 0) && prog.isFinished !== true
                : (prog.currentTime || 0) > 0 && prog.isFinished !== true
            if (!isStarted) continue
            var media2 = ent.media || {}
            var meta2 = media2.metadata || {}
            var frac2 = 0
            if (ie) {
                if (prog.currentPage !== undefined && prog.totalPages)
                    frac2 = prog.currentPage / prog.totalPages
                else if (prog.ebookProgress > 0)
                    frac2 = prog.ebookProgress
                else if (prog.progress > 0)
                    frac2 = prog.progress
                else
                    frac2 = prog.currentTime || 0
            } else {
                frac2 = prog.progress || (prog.currentTime / (prog.duration || 1)) || 0
            }

            var pan = ""
            if (meta2.authorName)
                pan = meta2.authorName
            else if (meta2.authors && meta2.authors.length > 0)
                pan = meta2.authors[0].name || ""

            var psn = ""
            if (meta2.seriesName)
                psn = meta2.seriesName.replace(/\s*#[\w.,]+\s*$/, "")
            else if (meta2.series) {
                if (Array.isArray(meta2.series) && meta2.series.length > 0) {
                    var se = meta2.series[0]
                    if (typeof se === "object" && se)
                        psn = (se.name || "").replace(/\s*#[\w.,]+\s*$/, "")
                } else if (typeof meta2.series === "object" && meta2.series !== null) {
                    psn = (meta2.series.name || meta2.series.Name || meta2.series.title || meta2.series.Title || "").replace(/\s*#[\w.,]+\s*$/, "")
                }
            }

            var pet = ie ? 1
                : ((media2.audioFiles || []).length || 1)

            inProgressBooks.push({
                id: pe.id,
                name: meta2.title || pe.id,
                author: pan,
                seriesName: psn,
                isEbook: ie,
                trackCount: pet,
                progressCurrent: frac2,
                progressDuration: 1,
                progressCurrentPage: prog.currentPage || 0,
                progressTotalPages: prog.totalPages || 0,
                progressPages: prog.totalPages || 0,
                progressText: Math.round(frac2 * 100) + "%"
            })
        }
    }

    hasAudiobooks = hasAudiobooks || narratorEntries.length > 0

    return {
        bookEntries: bookEntries,
        seriesEntries: seriesEntries,
        authorEntries: authorEntries,
        narratorEntries: narratorEntries,
        inProgressSeriesEntries: inProgressSeriesEntries,
        inProgressBooks: inProgressBooks,
        hasAudiobooks: hasAudiobooks
    }
}

function doSearchData(query, allItems, seriesList, authorList, collectionsList, playlistList) {
    var q = query.toLowerCase().trim()
    var books = []
    var series = []
    var authors = []
    var collections = []
    var playlists = []

    if (q.length === 0)
        return { books: books, series: series, authors: authors, collections: collections, playlists: playlists }

    for (var i = 0; i < allItems.length; ++i) {
        var item = allItems[i]
        var media = item.media || {}
        var metadata = media.metadata || {}
        var title = (metadata.title || "").toLowerCase()
        var author = ""
        if (metadata.authorName)
            author = metadata.authorName.toLowerCase()
        else {
            var authorsArr = metadata.authors || []
            author = authorsArr.length > 0 ? (authorsArr[0].name || "").toLowerCase() : ""
        }
        if (title.indexOf(q) >= 0 || author.indexOf(q) >= 0) {
            var itemIsEbook = !!(media.ebookFiles && media.ebookFiles.length > 0)
                || !!(media.ebookFile)
                || typeof media.ebookFormat === "string"
            var sn = ""
            if (metadata.seriesName)
                sn = metadata.seriesName.replace(/\s*#[\w.,]+\s*$/, "")
            else if (metadata.series) {
                if (Array.isArray(metadata.series) && metadata.series.length > 0) {
                    var se = metadata.series[0]
                    if (typeof se === "object" && se)
                        sn = (se.name || "").replace(/\s*#[\w.,]+\s*$/, "")
                } else if (typeof metadata.series === "object" && metadata.series !== null) {
                    sn = (metadata.series.name || metadata.series.Name || metadata.series.title || metadata.series.Title || "").replace(/\s*#[\w.,]+\s*$/, "")
                }
            }
            var trkCount = itemIsEbook ? 1
                : ((media.audioFiles || []).length || 1)

            books.push({
                id: item.id,
                name: metadata.title || item.id,
                author: metadata.authorName
                        || (metadata.authors && metadata.authors.length > 0
                            ? metadata.authors[0].name || "" : ""),
                isEbook: itemIsEbook,
                seriesName: sn,
                trackCount: trkCount,
                progressText: "",
                progressDuration: 0,
                progressPages: 0
            })
        }
    }

    for (var si = 0; si < seriesList.length; ++si) {
        var s = seriesList[si]
        if (s.name.toLowerCase().indexOf(q) >= 0)
            series.push({ name: s.name, count: s.count })
    }

    for (var ai = 0; ai < authorList.length; ++ai) {
        var a = authorList[ai]
        if (a.name.toLowerCase().indexOf(q) >= 0)
            authors.push({ name: a.name, count: a.count })
    }

    for (var ci = 0; ci < collectionsList.length; ++ci) {
        var c = collectionsList[ci]
        if (c.name.toLowerCase().indexOf(q) >= 0)
            collections.push({ name: c.name, bookCount: c.bookCount, bookIds: c.bookIds })
    }

    for (var pi = 0; pi < playlistList.length; ++pi) {
        var pl = playlistList[pi]
        if (pl.name.toLowerCase().indexOf(q) >= 0)
            playlists.push({ name: pl.name, count: pl.count, itemIds: pl.itemIds, id: pl.id })
    }

    return { books: books, series: series, authors: authors, collections: collections, playlists: playlists }
}

