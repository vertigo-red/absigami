.pragma library

.import "BookUtils.js" as BU

function isBookStarted(item, progressMap) {
    var p = progressMap[item.id]
    if (!p)
        p = item.userMediaProgress
    if (!p)
        p = ((item.media || {}).progress || {})
    if (BU.isEbook(item))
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

        var itemIsEbook = BU.isEbook(item)
        var sn = BU.extractSeriesName(item)

        var p = progressMap[item.id]
        if (!p)
            p = item.userMediaProgress
        if (!p)
            p = ((item.media || {}).progress || {})

        var pi = BU.progressInfo(item, progressMap)

        var an = BU.extractAuthorName(item)

        var trkCount = itemIsEbook ? 1
            : ((media.audioFiles || []).length || 1)

        bookEntries.push({
            id: item.id,
            name: metadata.title || item.id,
            author: an,
            seriesName: sn,
            isEbook: itemIsEbook,
            trackCount: trkCount,
            progressDuration: pi.progressDuration,
            progressPages: pi.progressPages,
            progressText: pi.progressText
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
                progressDuration: pi.progressDuration,
                progressPages: pi.progressPages,
                progressText: pi.progressText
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
            var ie = BU.isEbook(ent)
            var isStarted = ie
                ? ((prog.currentPage || 0) > 0 || (prog.currentTime || 0) > 0 || (prog.ebookProgress || 0) > 0 || (prog.progress || 0) > 0) && prog.isFinished !== true
                : (prog.currentTime || 0) > 0 && prog.isFinished !== true
            if (!isStarted) continue
            var media2 = ent.media || {}
            var meta2 = media2.metadata || {}
            var frac2 = BU.progressFraction(prog, ie)

            var pan = BU.extractAuthorName(ent)
            var psn = BU.extractSeriesName(ent)

            var pet = ie ? 1
                : ((media2.audioFiles || []).length || 1)

            inProgressBooks.push({
                id: pe.id,
                name: meta2.title || pe.id,
                author: pan,
                seriesName: psn,
                isEbook: ie,
                trackCount: pet,
                progressDuration: 1,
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

// Precompute the per-book display fields and lowercased search keys once,
// when the library is loaded, so that searching only has to run indexOf
// over ready-made strings instead of re-extracting metadata on every
// keystroke (which blocks the UI thread on large libraries).
function buildBookSearchIndex(allItems) {
    var index = []
    for (var i = 0; i < allItems.length; ++i) {
        var item = allItems[i]
        var media = item.media || {}
        var metadata = media.metadata || {}
        var itemIsEbook = BU.isEbook(item)
        var an = BU.extractAuthorName(item)
        var trkCount = itemIsEbook ? 1
            : ((media.audioFiles || []).length || 1)
        index.push({
            titleLower: (metadata.title || "").toLowerCase(),
            authorLower: an.toLowerCase(),
            entry: {
                id: item.id,
                name: metadata.title || item.id,
                author: an,
                isEbook: itemIsEbook,
                seriesName: BU.extractSeriesName(item),
                trackCount: trkCount,
                progressText: "",
                progressDuration: 0,
                progressPages: 0
            }
        })
    }
    return index
}

// All lists passed here are precomputed search indexes: book entries carry
// titleLower/authorLower, entity entries carry nameLower. Filtering is a
// plain substring test with no per-item metadata extraction or case folding.
function doSearchData(query, bookIndex, seriesList, authorList, collectionsList, playlistList) {
    var q = query.toLowerCase().trim()
    var books = []
    var series = []
    var authors = []
    var collections = []
    var playlists = []

    if (q.length === 0)
        return { books: books, series: series, authors: authors, collections: collections, playlists: playlists }

    for (var i = 0; i < bookIndex.length; ++i) {
        var b = bookIndex[i]
        if (b.titleLower.indexOf(q) >= 0 || b.authorLower.indexOf(q) >= 0)
            books.push(b.entry)
    }

    for (var si = 0; si < seriesList.length; ++si) {
        var s = seriesList[si]
        if (s.nameLower.indexOf(q) >= 0)
            series.push({ name: s.name, count: s.count })
    }

    for (var ai = 0; ai < authorList.length; ++ai) {
        var a = authorList[ai]
        if (a.nameLower.indexOf(q) >= 0)
            authors.push({ name: a.name, count: a.count })
    }

    for (var ci = 0; ci < collectionsList.length; ++ci) {
        var c = collectionsList[ci]
        if (c.nameLower.indexOf(q) >= 0)
            collections.push({ name: c.name, bookCount: c.bookCount, bookIds: c.bookIds })
    }

    for (var pi = 0; pi < playlistList.length; ++pi) {
        var pl = playlistList[pi]
        if (pl.nameLower.indexOf(q) >= 0)
            playlists.push({ name: pl.name, count: pl.count, itemIds: pl.itemIds, id: pl.id })
    }

    return { books: books, series: series, authors: authors, collections: collections, playlists: playlists }
}

