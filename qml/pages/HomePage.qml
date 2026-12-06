import QtQuick
import QtQuick.Controls 2.15 as Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../components"
import "../js/BookUtils.js" as U
import "../js/HomePageModels.js" as Models

Kirigami.Page {
    id: page
    title: qsTr("Absigami")

    property var allItems: []
    property string currentLibraryId: ""
    property bool isLoading: true
    property int pendingRequests: 0
    property bool searchVisible: false
    property bool isAudiobookLibrary: false
    property bool updatingLibraries: false
    property var progressMap: ({})
    property var personalizedEntities: []
    property string lastErrorMessage: ""

    // Precomputed search indexes (lowercased keys + display fields), rebuilt
    // when the library/models change rather than on every keystroke.
    property var searchBookIndex: []
    property var searchSeriesIndex: []
    property var searchAuthorIndex: []
    property var searchCollectionIndex: []
    property var searchPlaylistIndex: []
    onIsAudiobookLibraryChanged: rebuildContentTabModel()

    actions: [
        Kirigami.Action {
            icon.name: "edit-find"
            text: qsTr("Search")
            checkable: true
            checked: searchVisible
            visible: !Api.offlineMode
            onTriggered: {
                searchVisible = !searchVisible
                if (searchVisible)
                    searchField.forceActiveFocus()
            }
        },
        Kirigami.Action {
            icon.name: "view-refresh"
            text: qsTr("Sync")
            visible: !Api.offlineMode
            enabled: pendingRequests === 0
            onTriggered: forceSync()
        }
    ]

    ListModel { id: libModel }
    ListModel { id: bookModel }
    ListModel { id: seriesModel }
    ListModel { id: authorModel }
    ListModel { id: playlistModel }
    ListModel { id: collectionsModel }
    ListModel { id: narratorModel }
    ListModel { id: inProgressBooksModel }
    ListModel { id: inProgressSeriesModel }
    ListModel { id: searchBooksModel }
    ListModel { id: searchSeriesModel }
    ListModel { id: searchAuthorsModel }
    ListModel { id: searchCollectionsModel }
    ListModel { id: searchPlaylistsModel }
    ListModel { id: contentTabModel }
    ListModel { id: cachedBooksModel }

    Timer {
        id: rebuildTimer
        interval: 1
        repeat: false
        onTriggered: rebuildModels()
    }

    // Debounce search input so fast typing does not run a full library
    // scan on every keystroke; the scan runs once after a short pause.
    Timer {
        id: searchTimer
        interval: 250
        repeat: false
        onTriggered: doSearch(searchField.text)
    }

    Component {
        id: bookDelegate
        BookCard {
            bookId: model.id
            bookName: model.name
            bookAuthor: model.author
            bookSeries: model.seriesName || ""
            bookNumber: model.number || ""
            isEbook: model.isEbook
            trackCount: model.trackCount || 0
            progressText: model.progressText || ""
            progressDuration: model.progressDuration || 0
            progressPages: model.progressPages || 0
            onClicked: pageStack.push(Qt.resolvedUrl("BookDetailPage.qml"), {
                bookId: model.id, libraryId: currentLibraryId,
                bookName: model.name, bookAuthor: model.author
            })
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        Controls.Label {
            Layout.fillWidth: true
            visible: Api.offlineMode
            text: qsTr("Offline mode — server unavailable. Showing cached books. Reconnecting automatically…")
            color: Kirigami.Theme.neutralTextColor
            wrapMode: Text.Wrap
            leftPadding: Kirigami.Units.largeSpacing
            rightPadding: Kirigami.Units.largeSpacing
            topPadding: Kirigami.Units.smallSpacing
            bottomPadding: Kirigami.Units.smallSpacing
        }

        Controls.TabBar {
            id: libraryTabs
            Layout.fillWidth: true
            visible: libModel.count > 0

            Repeater {
                model: libModel
                StyledTabButton { text: model.name || qsTr("Library") }
            }

            onCurrentIndexChanged: {
                if (updatingLibraries) return
                if (libraryTabs.currentIndex >= 0 && libraryTabs.currentIndex < libModel.count) {
                    var lib = libModel.get(libraryTabs.currentIndex)
                    loadLibrary(lib.id)
                }
            }
        }

        Controls.TabBar {
            id: contentTabs
            Layout.fillWidth: true
            visible: !searchVisible
            Repeater {
                model: contentTabModel
                StyledTabButton {
                    text: model.text
                    iconName: model.iconName
                }
            }
        }

        Controls.ProgressBar {
            Layout.fillWidth: true
            indeterminate: true
            visible: page.isLoading
            height: Kirigami.Units.smallSpacing
        }

        Controls.Label {
            Layout.fillWidth: true
            visible: page.lastErrorMessage.length > 0 && !page.isLoading
            text: page.lastErrorMessage
            color: Kirigami.Theme.negativeTextColor
            wrapMode: Text.Wrap
            leftPadding: Kirigami.Units.largeSpacing
            rightPadding: Kirigami.Units.largeSpacing
            topPadding: Kirigami.Units.smallSpacing
            bottomPadding: Kirigami.Units.smallSpacing
        }

        ColumnLayout {
            visible: searchVisible
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 0

            Kirigami.SearchField {
                id: searchField
                Layout.fillWidth: true
                Layout.leftMargin: Kirigami.Units.largeSpacing
                Layout.rightMargin: Kirigami.Units.largeSpacing
                Layout.topMargin: Kirigami.Units.smallSpacing
                placeholderText: qsTr("Search books, authors, series, collections, playlists...")
                onTextChanged: {
                    if (text.trim().length === 0) {
                        searchTimer.stop()
                        doSearch(text)
                    } else {
                        searchTimer.restart()
                    }
                }
            }

            Kirigami.Separator {
                Layout.fillWidth: true
                Layout.topMargin: Kirigami.Units.smallSpacing
            }

            Flickable {
                Layout.fillWidth: true
                Layout.fillHeight: true
                contentHeight: searchResultsColumn.height
                clip: true

                Column {
                    id: searchResultsColumn
                    width: parent.width

                    Controls.Label {
                        anchors.horizontalCenter: parent.horizontalCenter
                        visible: searchField.text.trim().length === 0
                        text: qsTr("Start typing to search")
                        color: Kirigami.Theme.disabledTextColor
                        topPadding: Kirigami.Units.largeSpacing
                    }

                    Controls.Label {
                        anchors.horizontalCenter: parent.horizontalCenter
                        visible: searchField.text.trim().length > 0
                                 && searchBooksModel.count === 0
                                 && searchSeriesModel.count === 0
                                 && searchAuthorsModel.count === 0
                                 && searchCollectionsModel.count === 0
                                 && searchPlaylistsModel.count === 0
                        text: qsTr("No results found")
                        color: Kirigami.Theme.disabledTextColor
                        topPadding: Kirigami.Units.largeSpacing
                    }

                    Kirigami.Heading {
                        text: qsTr("Books")
                        level: 3
                        visible: searchBooksModel.count > 0
                        topPadding: Kirigami.Units.largeSpacing
                        leftPadding: Kirigami.Units.largeSpacing
                        rightPadding: Kirigami.Units.largeSpacing
                        bottomPadding: Kirigami.Units.smallSpacing
                    }

                    Repeater {
                        model: searchBooksModel
                        delegate: bookDelegate
                    }

                    Kirigami.Heading {
                        text: qsTr("Series")
                        level: 3
                        visible: searchSeriesModel.count > 0
                        topPadding: Kirigami.Units.largeSpacing
                        leftPadding: Kirigami.Units.largeSpacing
                        rightPadding: Kirigami.Units.largeSpacing
                        bottomPadding: Kirigami.Units.smallSpacing
                    }

                    Repeater {
                        model: searchSeriesModel
                        delegate: CategoryCard {
                            title: model.name
                            subtitle: qsTr("%n book(s)", "", model.count)
                            unnamedText: qsTr("(unnamed series)")
                            onActivated: {
                                var res = seriesBooks(model.name)
                                pageStack.push(Qt.resolvedUrl("FilteredBooksPage.qml"), {
                                    filterName: model.name,
                                    books: res.books,
                                    seriesNumbers: res.numbers,
                                    filterLibraryId: currentLibraryId
                                })
                            }
                        }
                    }

                    Kirigami.Heading {
                        text: qsTr("Playlists")
                        level: 3
                        visible: searchPlaylistsModel.count > 0
                        topPadding: Kirigami.Units.largeSpacing
                        leftPadding: Kirigami.Units.largeSpacing
                        rightPadding: Kirigami.Units.largeSpacing
                        bottomPadding: Kirigami.Units.smallSpacing
                    }

                    Repeater {
                        model: searchPlaylistsModel
                        delegate: CategoryCard {
                            title: model.name
                            subtitle: qsTr("%n item(s)", "", model.count)
                            unnamedText: qsTr("(unnamed playlist)")
                            onActivated: {
                                var matches = booksByIds(JSON.parse(model.itemIds || "[]"), model.id)
                                if (matches.length > 0) {
                                    var item = matches[0]
                                    pageStack.push(Qt.resolvedUrl("BookDetailPage.qml"), {
                                        bookId: item.id,
                                        libraryId: currentLibraryId,
                                        bookName: (item.media || {}).metadata.title || item.id,
                                        bookAuthor: U.extractAuthorName(item)
                                    })
                                }
                            }
                        }
                    }
                }
            }
        }

        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: !searchVisible

            StackLayout {
                currentIndex: contentViewIndex(contentTabs.currentIndex)
                anchors.fill: parent

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    Kirigami.Heading {
                        text: qsTr("Started Books")
                        level: 2
                        topPadding: Kirigami.Units.largeSpacing
                        leftPadding: Kirigami.Units.largeSpacing
                        rightPadding: Kirigami.Units.largeSpacing
                        bottomPadding: Kirigami.Units.smallSpacing
                    }

                    Kirigami.CardsListView {
                        clip: true
                        model: inProgressBooksModel
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        delegate: bookDelegate
                    }

                    Item { height: Kirigami.Units.largeSpacing; width: parent.width }

                    Kirigami.Separator { Layout.fillWidth: true }

                    Item { height: Kirigami.Units.largeSpacing; width: parent.width }

                    Kirigami.Heading {
                        text: qsTr("Series with Unstarted Books")
                        level: 2
                        leftPadding: Kirigami.Units.largeSpacing
                        rightPadding: Kirigami.Units.largeSpacing
                        bottomPadding: Kirigami.Units.smallSpacing
                    }

                    Kirigami.CardsListView {
                        clip: true
                        model: inProgressSeriesModel
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        delegate: CategoryCard {
                            title: model.name
                            subtitle: qsTr("%1 / %2 books").arg(model.startedCount).arg(model.count)
                            unnamedText: qsTr("(unnamed series)")
                            onActivated: {
                                var res = seriesBooks(model.name)
                                pageStack.push(Qt.resolvedUrl("FilteredBooksPage.qml"), {
                                    filterName: model.name,
                                    books: res.books,
                                    seriesNumbers: res.numbers
                                })
                            }
                        }
                    }

                    Item { height: Kirigami.Units.largeSpacing; width: parent.width }

                    Kirigami.PlaceholderMessage {
                        Layout.fillWidth: true
                        Layout.alignment: Qt.AlignHCenter
                        visible: inProgressBooksModel.count === 0 && inProgressSeriesModel.count === 0
                        text: qsTr("No in-progress books")
                    }
                }

                Kirigami.CardsListView {
                    clip: true
                model: bookModel
                delegate: bookDelegate
                Kirigami.PlaceholderMessage {
                    anchors.centerIn: parent
                    visible: bookModel.count === 0
                    text: qsTr("No books in this library")
                }
            }

            Kirigami.CardsListView {
                clip: true
                model: seriesModel
                delegate: CategoryCard {
                    title: model.name
                    subtitle: qsTr("%n book(s)", "", model.count)
                    unnamedText: qsTr("(unnamed series)")
                    onActivated: {
                        var res = seriesBooks(model.name)
                        pageStack.push(Qt.resolvedUrl("FilteredBooksPage.qml"), {
                            filterName: model.name,
                            books: res.books,
                            seriesNumbers: res.numbers,
                            filterLibraryId: currentLibraryId
                        })
                    }
                }
                Kirigami.PlaceholderMessage {
                    anchors.centerIn: parent
                    visible: seriesModel.count === 0
                    text: qsTr("No series")
                }
            }

            Kirigami.CardsListView {
                clip: true
                model: authorModel
                delegate: CategoryCard {
                    title: model.name
                    subtitle: qsTr("%n book(s)", "", model.count)
                    unnamedText: qsTr("(unknown author)")
                    onActivated: {
                        pageStack.push(Qt.resolvedUrl("FilteredBooksPage.qml"), {
                            filterName: model.name,
                            books: authorBooks(model.name),
                            filterLibraryId: currentLibraryId
                        })
                    }
                }
                Kirigami.PlaceholderMessage {
                    anchors.centerIn: parent
                    visible: authorModel.count === 0
                    text: qsTr("No authors")
                }
            }

            Kirigami.CardsListView {
                clip: true
                model: collectionsModel
                delegate: CategoryCard {
                    title: model.name
                    subtitle: qsTr("%n book(s)", "", model.bookCount)
                    unnamedText: qsTr("(unnamed collection)")
                    onActivated: {
                        pageStack.push(Qt.resolvedUrl("FilteredBooksPage.qml"), {
                            filterName: model.name,
                            books: booksByIds(JSON.parse(model.bookIds || "[]")),
                            filterLibraryId: currentLibraryId
                        })
                    }
                }
                Kirigami.PlaceholderMessage {
                    anchors.centerIn: parent
                    visible: collectionsModel.count === 0
                    text: qsTr("No collections")
                }
            }

            Kirigami.CardsListView {
                clip: true
                model: playlistModel
                delegate: CategoryCard {
                    title: model.name
                    subtitle: qsTr("%n item(s)", "", model.count)
                    unnamedText: qsTr("(unnamed playlist)")
                    onActivated: {
                        pageStack.push(Qt.resolvedUrl("FilteredBooksPage.qml"), {
                            filterName: model.name,
                            books: booksByIds(JSON.parse(model.itemIds || "[]"), model.id),
                            filterLibraryId: currentLibraryId
                        })
                    }
                }
                Kirigami.PlaceholderMessage {
                    anchors.centerIn: parent
                    visible: playlistModel.count === 0
                    text: qsTr("No playlists")
                }
        }
            Kirigami.CardsListView {
                clip: true
                model: narratorModel
                delegate: CategoryCard {
                    title: model.name
                    subtitle: qsTr("%n book(s)", "", model.count)
                    unnamedText: qsTr("(unknown narrator)")
                    onActivated: {
                        pageStack.push(Qt.resolvedUrl("FilteredBooksPage.qml"), {
                            filterName: model.name,
                            books: narratorBooks(model.name),
                            filterLibraryId: currentLibraryId
                        })
                    }
                }
                Kirigami.PlaceholderMessage {
                    anchors.centerIn: parent
                    visible: narratorModel.count === 0
                    text: qsTr("No narrators")
                }
            }

            Kirigami.CardsListView {
                clip: true
                model: cachedBooksModel
                delegate: bookDelegate
                Kirigami.PlaceholderMessage {
                    anchors.centerIn: parent
                    visible: cachedBooksModel.count === 0
                    text: qsTr("No cached books")
                }
            }
            }
        }
    }

    Connections {
        target: Api
        function onOfflineModeChanged() {
            if (!Api.offlineMode)
                return
            rebuildContentTabModel()
            if (currentLibraryId) {
                Api.emitCachedLibraryItems(currentLibraryId)
                Api.emitCachedPlaylists()
                Api.emitCachedCollections(currentLibraryId)
            } else {
                Api.emitCachedLibraries()
            }
            pendingRequests = 0
            isLoading = false
        }
        function onLibrariesFetched(libs) {
            var prevId = currentLibraryId
            var prevIndex = libraryTabs.currentIndex
            updatingLibraries = true
            libraryTabs.currentIndex = -1
            libModel.clear()
            for (var i = 0; i < libs.length; ++i)
                libModel.append(libs[i])
            if (libModel.count > 0) {
                var idx = -1
                if (prevId) {
                    for (var i = 0; i < libModel.count; ++i) {
                        if (libModel.get(i).id === prevId) {
                            idx = i
                            break
                        }
                    }
                }
                idx = idx >= 0 ? idx : 0
                libraryTabs.currentIndex = idx
                updatingLibraries = false
                var newId = libModel.get(idx).id
                if (newId !== currentLibraryId)
                    loadLibrary(newId)
            } else {
                currentLibraryId = ""
                updatingLibraries = false
            }
        }
        function onLibraryItemsFetched(items) {
            allItems = items
            searchBookIndex = Models.buildBookSearchIndex(items)
            pendingRequests--
            if (pendingRequests <= 0) isLoading = false
            rebuildTimer.start()
        }
        function onPlaylistsFetched(playlists) {
            pendingRequests--
            if (pendingRequests <= 0) isLoading = false
            playlistModel.clear()
            for (var i = 0; i < playlists.length; ++i) {
                var pl = playlists[i]
                var plItems = pl.items || []
                var itemIds = []
                for (var ii = 0; ii < plItems.length; ++ii)
                    itemIds.push(plItems[ii].libraryItemId)
                playlistModel.append({
                    id: pl.id,
                    name: pl.name || "Playlist " + (i + 1),
                    count: plItems.length,
                    itemIds: JSON.stringify(itemIds)
                })
            }
            rebuildTimer.start()
        }
        function onCollectionsFetched(collections) {
            pendingRequests--
            if (pendingRequests <= 0) isLoading = false
            collectionsModel.clear()
            var sorted = []
            for (var i = 0; i < collections.length; ++i) {
                var coll = collections[i]
                var collBooks = coll.books || []
                var ids = []
                for (var bi = 0; bi < collBooks.length; ++bi)
                    ids.push(collBooks[bi].id)
                sorted.push({
                    id: coll.id,
                    name: coll.name || "Collection " + (i + 1),
                    bookIds: JSON.stringify(ids),
                    bookCount: ids.length
                })
            }
            sorted.sort(function(a, b) { return a.name.localeCompare(b.name) })
            for (var j = 0; j < sorted.length; ++j)
                collectionsModel.append(sorted[j])
            rebuildTimer.start()
        }
        function onRequestError(msg) {
            console.warn("API error:", msg)
            pendingRequests = Math.max(0, pendingRequests - 1)
            if (pendingRequests <= 0)
                isLoading = false
            lastErrorMessage = msg
        }
        function onUserProgressData(progressList) {
            progressMap = Models.buildProgressMap(progressList)
            rebuildTimer.start()
        }
        function onPersonalizedFetched(categories) {
            pendingRequests--
            if (pendingRequests <= 0) isLoading = false
            personalizedEntities = []
            if (!categories || !categories.length) return
            var personalItems = []
            for (var ci = 0; ci < categories.length; ++ci) {
                var cat = categories[ci]
                var catEntities = cat.entities || []
                if ((cat.type === "book" || cat.id === "continue-listening" || cat.id === "continue-reading") && catEntities.length > 0) {
                    for (var ei = 0; ei < catEntities.length; ++ei) {
                        var ent = catEntities[ei]
                        var prog = ent.userMediaProgress || ent.mediaProgress
                        if (prog) {
                            var lid = prog.libraryItemId || ent.id
                            if (lid && !progressMap[lid]) {
                                progressMap[lid] = prog
                            }
                            personalItems.push({ item: ent, id: lid || ent.id })
                        } else if (ent.id && progressMap[ent.id]) {
                            personalItems.push({ item: ent, id: ent.id })
                        }
                    }
                }
            }
            personalizedEntities = personalItems
            if (personalItems.length > 0)
                rebuildTimer.start()
        }
    }

    Connections {
        target: Api
        function onMediaCacheItemProgress() {
            rebuildCachedModel()
        }
        function onMediaCacheItemCached() {
            rebuildCachedModel()
        }
        function onMediaCacheTrackCached() {
            rebuildCachedModel()
        }
        function onDownloadQueueProgressChanged() {
            rebuildCachedModel()
        }
    }

    Component.onCompleted: {
        if (Api.offlineMode)
            Api.setServerUrl(AppSettings.serverUrl)
        rebuildContentTabModel()
        Api.emitCachedLibraries()
        if (Api.offlineMode) {
            pendingRequests = 0
            isLoading = false
        } else {
            Api.fetchLibraries()
        }
    }

    function loadLibrary(libId) {
        if (libId === currentLibraryId || !libId) return
        currentLibraryId = libId
        Api.setCurrentLibraryId(libId)
        if (Api.offlineMode) {
            Api.emitCachedLibraryItems(libId)
            Api.emitCachedPlaylists()
            Api.emitCachedCollections(libId)
            pendingRequests = 0
            isLoading = false
            return
        }
        Api.emitCachedLibraryItems(libId)
        Api.emitCachedPlaylists()
        Api.emitCachedCollections(libId)
        pendingRequests = 4
        isLoading = true
        Api.fetchLibraryItems(libId)
        Api.fetchPlaylists()
        Api.fetchCollections(libId)
        Api.fetchPersonalized(libId)
    }

    function forceSync() {
        if (!currentLibraryId) return
        pendingRequests = 4
        isLoading = true
        Api.fetchLibraryItems(currentLibraryId)
        Api.fetchPlaylists()
        Api.fetchCollections(currentLibraryId)
        Api.fetchPersonalized(currentLibraryId)
    }

    function seriesBooks(name) {
        var books = []
        for (var i = 0; i < allItems.length; ++i) {
            var item = allItems[i]
            if (U.extractSeriesName(item) === name)
                books.push(item)
        }
        books.sort(U.seriesNumberCompare)
        var numbers = []
        for (var i = 0; i < books.length; ++i)
            numbers.push(U.extractSeriesNumber(books[i]))
        return { books: books, numbers: numbers }
    }

    function authorBooks(name) {
        var books = []
        for (var i = 0; i < allItems.length; ++i) {
            var item = allItems[i]
            if (U.extractAuthorName(item) === name)
                books.push(item)
        }
        return books
    }

    function narratorBooks(name) {
        var books = []
        for (var i = 0; i < allItems.length; ++i) {
            var item = allItems[i]
            if (((item.media || {}).metadata || {}).narratorName === name)
                books.push(item)
        }
        return books
    }

    function booksByIds(ids, extraId) {
        var byId = {}
        for (var i = 0; i < allItems.length; ++i)
            byId[allItems[i].id] = allItems[i]
        var books = []
        for (var i = 0; i < ids.length; ++i) {
            if (byId[ids[i]])
                books.push(byId[ids[i]])
        }
        if (extraId && byId[extraId] && ids.indexOf(extraId) < 0)
            books.push(byId[extraId])
        return books
    }

    function doSearch(query) {
        searchBooksModel.clear()
        searchSeriesModel.clear()
        searchAuthorsModel.clear()
        searchCollectionsModel.clear()
        searchPlaylistsModel.clear()

        if (query.trim().length === 0) return

        var result = Models.doSearchData(query, searchBookIndex,
            searchSeriesIndex, searchAuthorIndex,
            searchCollectionIndex, searchPlaylistIndex)

        for (var bi = 0; bi < result.books.length; ++bi)
            searchBooksModel.append(result.books[bi])
        for (var si2 = 0; si2 < result.series.length; ++si2)
            searchSeriesModel.append(result.series[si2])
        for (var ai2 = 0; ai2 < result.authors.length; ++ai2)
            searchAuthorsModel.append(result.authors[ai2])
        for (var ci2 = 0; ci2 < result.collections.length; ++ci2)
            searchCollectionsModel.append(result.collections[ci2])
        for (var pi2 = 0; pi2 < result.playlists.length; ++pi2)
            searchPlaylistsModel.append(result.playlists[pi2])
    }

    function rebuildContentTabModel() {
        var prevIndex = contentTabs.currentIndex
        contentTabModel.clear()
        if (Api.offlineMode) {
            contentTabModel.append({ text: qsTr("Cached"), iconName: "folder-download", viewIndex: 7 })
            contentTabs.currentIndex = 0
            return
        }
        contentTabModel.append({ text: qsTr("In Progress"), iconName: "media-playback-start", viewIndex: 0 })
        contentTabModel.append({ text: qsTr("All"), iconName: "view-list-details", viewIndex: 1 })
        contentTabModel.append({ text: qsTr("Series"), iconName: "view-list-tree", viewIndex: 2 })
        contentTabModel.append({ text: qsTr("Authors"), iconName: "user-properties", viewIndex: 3 })
        contentTabModel.append({ text: qsTr("Collections"), iconName: "folder", viewIndex: 4 })
        if (isAudiobookLibrary) {
            contentTabModel.append({ text: qsTr("Playlists"), iconName: "media-playlist-shuffle", viewIndex: 5 })
            contentTabModel.append({ text: qsTr("Narrators"), iconName: "view-media-artist", viewIndex: 6 })
        }
        contentTabModel.append({ text: qsTr("Cached"), iconName: "folder-download", viewIndex: 7 })
        if (prevIndex >= 0 && prevIndex < contentTabModel.count)
            contentTabs.currentIndex = prevIndex
        if (contentTabs.currentIndex >= contentTabModel.count)
            contentTabs.currentIndex = Math.max(0, contentTabModel.count - 1)
    }

    function rebuildModels() {
        var storedProgress = Api.userProgress()
        if (storedProgress && storedProgress.length > 0)
            progressMap = Models.buildProgressMap(storedProgress)

        var data = Models.rebuildModelsData(allItems, progressMap, personalizedEntities)

        bookModel.clear()
        for (var bi = 0; bi < data.bookEntries.length; ++bi)
            bookModel.append(data.bookEntries[bi])

        seriesModel.clear()
        for (var si = 0; si < data.seriesEntries.length; ++si)
            seriesModel.append(data.seriesEntries[si])

        authorModel.clear()
        for (var ai = 0; ai < data.authorEntries.length; ++ai)
            authorModel.append(data.authorEntries[ai])

        narratorModel.clear()
        for (var ni = 0; ni < data.narratorEntries.length; ++ni)
            narratorModel.append(data.narratorEntries[ni])

        inProgressSeriesModel.clear()
        for (var psi = 0; psi < data.inProgressSeriesEntries.length; ++psi)
            inProgressSeriesModel.append(data.inProgressSeriesEntries[psi])

        inProgressBooksModel.clear()
        for (var ipi = 0; ipi < data.inProgressBooks.length; ++ipi)
            inProgressBooksModel.append(data.inProgressBooks[ipi])

        isAudiobookLibrary = data.hasAudiobooks
        rebuildCachedModel()
        rebuildSearchEntityIndexes()
    }

    function rebuildSearchEntityIndexes() {
        var series = []
        for (var si = 0; si < seriesModel.count; ++si) {
            var s = seriesModel.get(si)
            series.push({ name: s.name, count: s.count,
                          nameLower: (s.name || "").toLowerCase() })
        }
        searchSeriesIndex = series

        var authors = []
        for (var ai = 0; ai < authorModel.count; ++ai) {
            var a = authorModel.get(ai)
            authors.push({ name: a.name, count: a.count,
                           nameLower: (a.name || "").toLowerCase() })
        }
        searchAuthorIndex = authors

        var collections = []
        for (var ci = 0; ci < collectionsModel.count; ++ci) {
            var c = collectionsModel.get(ci)
            collections.push({ name: c.name, bookCount: c.bookCount,
                               bookIds: c.bookIds,
                               nameLower: (c.name || "").toLowerCase() })
        }
        searchCollectionIndex = collections

        var playlists = []
        for (var pi = 0; pi < playlistModel.count; ++pi) {
            var pl = playlistModel.get(pi)
            playlists.push({ name: pl.name, count: pl.count,
                             itemIds: pl.itemIds, id: pl.id,
                             nameLower: (pl.name || "").toLowerCase() })
        }
        searchPlaylistIndex = playlists
    }

    function rebuildCachedModel() {
        cachedBooksModel.clear()
        for (var i = 0; i < bookModel.count; ++i) {
            var entry = bookModel.get(i)
            if (Api.itemCacheProgress(entry.id) > 0)
                cachedBooksModel.append(entry)
        }
    }

    function contentViewIndex(tabIndex) {
        if (tabIndex < 0 || tabIndex >= contentTabModel.count)
            return 0
        return contentTabModel.get(tabIndex).viewIndex
    }
}
