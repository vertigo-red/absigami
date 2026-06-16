import QtQuick
import QtQuick.Controls 2.15 as Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import abs 1.0
import "BookUtils.js" as U

Kirigami.Page {
    id: page
    title: "Absigami"

    property var allItems: []
    property string currentLibraryId: ""
    property bool isLoading: true
    property int pendingRequests: 0
    property bool searchVisible: false
    property bool isAudiobookLibrary: false
    property bool updatingLibraries: false
    property var progressMap: ({})
    property var personalizedEntities: []
    onIsAudiobookLibraryChanged: rebuildContentTabModel()

    actions: [
        Kirigami.Action {
            icon.name: "edit-find"
            text: "Search"
            checkable: true
            checked: searchVisible
            onTriggered: {
                searchVisible = !searchVisible
                if (searchVisible)
                    searchField.forceActiveFocus()
            }
        },
        Kirigami.Action {
            icon.name: "view-refresh"
            text: "Sync"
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

    Timer {
        id: rebuildTimer
        interval: 1
        repeat: false
        onTriggered: rebuildModels()
    }

    Component {
        id: bookDelegate
        Kirigami.AbstractCard {
            contentItem: RowLayout {
                spacing: Kirigami.Units.largeSpacing

                Item {
                    Layout.preferredWidth: Kirigami.Units.iconSizes.medium
                    Layout.preferredHeight: Kirigami.Units.iconSizes.medium
                    Layout.alignment: Qt.AlignVCenter
                    Image {
                        id: coverImg
                        anchors.fill: parent
                        source: Api.coverUrl(model.id)
                        fillMode: Image.PreserveAspectFit
                        visible: status === Image.Ready
                    }
                    Kirigami.Icon {
                        anchors.fill: parent
                        source: model.isEbook ? "x-office-document" : "audio-x-generic"
                        visible: coverImg.status !== Image.Ready
                    }
                }

                Controls.Label {
                    text: model.number || ""
                    font.weight: Font.Bold
                    color: Kirigami.Theme.disabledTextColor
                    visible: text.length > 0
                    Layout.alignment: Qt.AlignVCenter
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignVCenter
                    spacing: Kirigami.Units.smallSpacing
                    Controls.Label {
                        text: model.name || "(untitled)"
                        font.weight: Font.Bold
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }
                    Controls.Label {
                        text: model.seriesName || ""
                        color: Kirigami.Theme.disabledTextColor
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                        visible: text.length > 0
                        font.italic: true
                    }
                    Controls.Label {
                        text: model.author || "Unknown author"
                        color: Kirigami.Theme.disabledTextColor
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }
                    Controls.Label {
                        text: model.progressText || ""
                        color: Kirigami.Theme.disabledTextColor
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                        font.pointSize: Kirigami.Theme.defaultFont.pointSize - 2
                        visible: model.progressDuration > 0 || model.progressPages > 0
                    }
                }
            }
            onClicked: pageStack.push(Qt.resolvedUrl("BookDetailPage.qml"), {
                bookId: model.id,
                libraryId: currentLibraryId,
                bookName: model.name,
                bookAuthor: model.author
            })
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        Controls.TabBar {
            id: libraryTabs
            Layout.fillWidth: true
            visible: libModel.count > 0

            Repeater {
                model: libModel
                StyledTabButton { text: model.name || "Library" }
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
            id: loadingBar
            Layout.fillWidth: true
            indeterminate: true
            visible: page.isLoading
            height: Kirigami.Units.smallSpacing
        }

        ColumnLayout {
            id: searchLayout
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
                placeholderText: "Search books, authors, series, collections, playlists..."
                onTextChanged: doSearch(text)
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
                        text: "Start typing to search"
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
                        text: "No results found"
                        color: Kirigami.Theme.disabledTextColor
                        topPadding: Kirigami.Units.largeSpacing
                    }

                    Kirigami.Heading {
                        text: "Books"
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
                        text: "Series"
                        level: 3
                        visible: searchSeriesModel.count > 0
                        topPadding: Kirigami.Units.largeSpacing
                        leftPadding: Kirigami.Units.largeSpacing
                        rightPadding: Kirigami.Units.largeSpacing
                        bottomPadding: Kirigami.Units.smallSpacing
                    }

                    Repeater {
                        model: searchSeriesModel
                        delegate: Kirigami.AbstractCard {
                            contentItem: ColumnLayout {
                                Layout.leftMargin: Kirigami.Units.largeSpacing
                                Layout.rightMargin: Kirigami.Units.largeSpacing
                                spacing: Kirigami.Units.smallSpacing
                                Controls.Label {
                                    text: model.name || "(unnamed series)"
                                    font.weight: Font.Bold
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }
                                Controls.Label {
                                    text: model.count === 1 ? "1 book" : model.count + " books"
                                    color: Kirigami.Theme.disabledTextColor
                                    Layout.fillWidth: true
                                }
                            }
                            onClicked: {
                                var plItemIds = JSON.parse(model.itemIds || "[]")
                                var books = []
                                for (var i = 0; i < allItems.length; ++i) {
                                    if (plItemIds.indexOf(allItems[i].id) >= 0
                                            || allItems[i].id === model.id)
                                        books.push(allItems[i])
                                }
                                pageStack.push(Qt.resolvedUrl("FilteredBooksPage.qml"), {
                                    filterName: model.name,
                                    books: books,
                                    filterLibraryId: currentLibraryId
                                })
                            }
                        }
                    }

                    Kirigami.Heading {
                        text: "Playlists"
                        level: 3
                        visible: searchPlaylistsModel.count > 0
                        topPadding: Kirigami.Units.largeSpacing
                        leftPadding: Kirigami.Units.largeSpacing
                        rightPadding: Kirigami.Units.largeSpacing
                        bottomPadding: Kirigami.Units.smallSpacing
                    }

                    Repeater {
                        model: searchPlaylistsModel
                        delegate: Kirigami.AbstractCard {
                            contentItem: ColumnLayout {
                                Layout.leftMargin: Kirigami.Units.largeSpacing
                                Layout.rightMargin: Kirigami.Units.largeSpacing
                                spacing: Kirigami.Units.smallSpacing
                                Controls.Label {
                                    text: model.name || "(unnamed playlist)"
                                    font.weight: Font.Bold
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }
                                Controls.Label {
                                    text: model.count === 1 ? "1 item" : model.count + " items"
                                    color: Kirigami.Theme.disabledTextColor
                                    Layout.fillWidth: true
                                }
                            }
                            onClicked: {
                                var plItemIds = JSON.parse(model.itemIds || "[]")
                                for (var i = 0; i < allItems.length; ++i) {
                                    var item = allItems[i]
                                    if (plItemIds.indexOf(item.id) >= 0
                                            || item.id === model.id) {
                                        var media = item.media || {}
                                        var metadata = media.metadata || {}
                                        pageStack.push(Qt.resolvedUrl("BookDetailPage.qml"), {
                                            bookId: item.id,
                                            libraryId: currentLibraryId,
                                            bookName: metadata.title || item.id,
                                            bookAuthor: metadata.authorName || ""
                                        })
                                        break
                                    }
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
                currentIndex: contentTabs.currentIndex
                anchors.fill: parent

                ColumnLayout {
                    id: inProgressColumn
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    Kirigami.Heading {
                        text: "Started Books"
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
                        delegate: Kirigami.AbstractCard {
                            contentItem: RowLayout {
                                spacing: Kirigami.Units.largeSpacing

                                Item {
                                    Layout.preferredWidth: Kirigami.Units.iconSizes.medium
                                    Layout.preferredHeight: Kirigami.Units.iconSizes.medium
                                    Layout.alignment: Qt.AlignVCenter
                                    Image {
                                        id: coverImg
                                        anchors.fill: parent
                                        source: Api.coverUrl(model.id)
                                        fillMode: Image.PreserveAspectFit
                                        visible: status === Image.Ready
                                    }
                                    Kirigami.Icon {
                                        anchors.fill: parent
                                        source: model.isEbook ? "x-office-document" : "audio-x-generic"
                                        visible: coverImg.status !== Image.Ready
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    Layout.alignment: Qt.AlignVCenter
                                    spacing: Kirigami.Units.smallSpacing
                                    Controls.Label {
                                        text: model.name || "(untitled)"
                                        font.weight: Font.Bold
                                        elide: Text.ElideRight
                                        Layout.fillWidth: true
                                    }
                                    Controls.Label {
                                        text: model.seriesName || ""
                                        color: Kirigami.Theme.disabledTextColor
                                        elide: Text.ElideRight
                                        Layout.fillWidth: true
                                        visible: text.length > 0
                                        font.italic: true
                                    }
                                    Controls.Label {
                                        text: model.author || "Unknown author"
                                        color: Kirigami.Theme.disabledTextColor
                                        elide: Text.ElideRight
                                        Layout.fillWidth: true
                                    }
                                    Controls.Label {
                                        text: model.progressText || ""
                                        color: Kirigami.Theme.disabledTextColor
                                        elide: Text.ElideRight
                                        Layout.fillWidth: true
                                        font.pointSize: Kirigami.Theme.defaultFont.pointSize - 2
                                        visible: model.progressDuration > 0 || model.progressPages > 0
                                    }
                                }
                            }
                            onClicked: pageStack.push(Qt.resolvedUrl("BookDetailPage.qml"), {
                                bookId: model.id,
                                libraryId: currentLibraryId,
                                bookName: model.name,
                                bookAuthor: model.author
                            })
                        }
                    }

                    Item { height: Kirigami.Units.largeSpacing; width: parent.width }

                    Kirigami.Separator { Layout.fillWidth: true }

                    Item { height: Kirigami.Units.largeSpacing; width: parent.width }

                    Kirigami.Heading {
                        text: "Series with Unstarted Books"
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
                        delegate: Kirigami.AbstractCard {
                            contentItem: ColumnLayout {
                                Layout.leftMargin: Kirigami.Units.largeSpacing
                                Layout.rightMargin: Kirigami.Units.largeSpacing
                                spacing: Kirigami.Units.smallSpacing
                                Controls.Label {
                                    text: model.name || "(unnamed series)"
                                    font.weight: Font.Bold
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }
                                Controls.Label {
                                    text: model.startedCount + " / " + model.count + " books"
                                    color: Kirigami.Theme.disabledTextColor
                                    Layout.fillWidth: true
                                }
                            }
                            onClicked: {
                                var entry = inProgressSeriesModel.get(index)
                                var books = []
                                for (var i = 0; i < allItems.length; ++i) {
                                    var item = allItems[i]
                                    var sn = U.extractSeriesName(item)
                                    if (sn === entry.name)
                                        books.push(item)
                                }
                                books.sort(U.seriesNumberCompare)
                                var numbers = []
                                for (var i = 0; i < books.length; ++i)
                                    numbers.push(U.extractSeriesNumber(books[i]))
                                pageStack.push(Qt.resolvedUrl("FilteredBooksPage.qml"), {
                                    filterName: entry.name,
                                    books: books,
                                    seriesNumbers: numbers
                                })
                            }
                        }
                    }

                    Item { height: Kirigami.Units.largeSpacing; width: parent.width }

                    Kirigami.PlaceholderMessage {
                        Layout.fillWidth: true
                        Layout.alignment: Qt.AlignHCenter
                        visible: inProgressBooksModel.count === 0 && inProgressSeriesModel.count === 0
                        text: "No in-progress books"
                    }
                }

                Kirigami.CardsListView {
                    clip: true
                model: bookModel
                delegate: bookDelegate
                Kirigami.PlaceholderMessage {
                    anchors.centerIn: parent
                    visible: bookModel.count === 0
                    text: "No books in this library"
                }
            }

            Kirigami.CardsListView {
                clip: true
                model: seriesModel
                delegate: Kirigami.AbstractCard {
                    contentItem: ColumnLayout {
                        Layout.leftMargin: Kirigami.Units.largeSpacing
                        Layout.rightMargin: Kirigami.Units.largeSpacing
                        spacing: Kirigami.Units.smallSpacing
                        Controls.Label {
                            text: model.name || "(unnamed series)"
                            font.weight: Font.Bold
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                        Controls.Label {
                            text: model.count === 1 ? "1 book" : model.count + " books"
                            color: Kirigami.Theme.disabledTextColor
                            Layout.fillWidth: true
                        }
                    }
                    onClicked: {
                        var entry = seriesModel.get(index)
                        var books = []
                        for (var i = 0; i < allItems.length; ++i) {
                            var item = allItems[i]
                            var sn = U.extractSeriesName(item)
                            if (sn === entry.name)
                                books.push(item)
                        }
                        books.sort(U.seriesNumberCompare)
                        var numbers = []
                        for (var i = 0; i < books.length; ++i)
                            numbers.push(U.extractSeriesNumber(books[i]))
                        pageStack.push(Qt.resolvedUrl("FilteredBooksPage.qml"), {
                            filterName: entry.name,
                            books: books,
                            seriesNumbers: numbers,
                            filterLibraryId: currentLibraryId
                        })
                    }
                }
                Kirigami.PlaceholderMessage {
                    anchors.centerIn: parent
                    visible: seriesModel.count === 0
                    text: "No series"
                }
            }

            Kirigami.CardsListView {
                clip: true
                model: authorModel
                delegate: Kirigami.AbstractCard {
                    contentItem: ColumnLayout {
                        Layout.leftMargin: Kirigami.Units.largeSpacing
                        Layout.rightMargin: Kirigami.Units.largeSpacing
                        spacing: Kirigami.Units.smallSpacing
                        Controls.Label {
                            text: model.name || "(unknown author)"
                            font.weight: Font.Bold
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                        Controls.Label {
                            text: model.count === 1 ? "1 book" : model.count + " books"
                            color: Kirigami.Theme.disabledTextColor
                            Layout.fillWidth: true
                        }
                    }
                    onClicked: {
                        var entry = authorModel.get(index)
                        var books = []
                        for (var i = 0; i < allItems.length; ++i) {
                            var item = allItems[i]
                            var metadata = (item.media || {}).metadata || {}
                            var an = metadata.authorName || ""
                            if (!an) {
                                var authors = metadata.authors || []
                                an = authors.length > 0 ? authors[0].name || "" : ""
                            }
                            if (an === entry.name)
                                books.push(item)
                        }
                        pageStack.push(Qt.resolvedUrl("FilteredBooksPage.qml"), {
                            filterName: entry.name,
                            books: books,
                            filterLibraryId: currentLibraryId
                        })
                    }
                }
                Kirigami.PlaceholderMessage {
                    anchors.centerIn: parent
                    visible: authorModel.count === 0
                    text: "No authors"
                }
            }

            Kirigami.CardsListView {
                clip: true
                model: collectionsModel
                delegate: Kirigami.AbstractCard {
                    contentItem: ColumnLayout {
                        Layout.leftMargin: Kirigami.Units.largeSpacing
                        Layout.rightMargin: Kirigami.Units.largeSpacing
                        spacing: Kirigami.Units.smallSpacing
                        Controls.Label {
                            text: model.name || "(unnamed collection)"
                            font.weight: Font.Bold
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                        Controls.Label {
                            text: model.bookCount === 1 ? "1 book" : model.bookCount + " books"
                            color: Kirigami.Theme.disabledTextColor
                            Layout.fillWidth: true
                        }
                    }
                    onClicked: {
                        var coll = collectionsModel.get(index)
                        var ids = JSON.parse(coll.bookIds || "[]")
                        var books = []
                        for (var i = 0; i < allItems.length; ++i) {
                            if (ids.indexOf(allItems[i].id) >= 0)
                                books.push(allItems[i])
                        }
                        pageStack.push(Qt.resolvedUrl("FilteredBooksPage.qml"), {
                            filterName: coll.name,
                            books: books,
                            filterLibraryId: currentLibraryId
                        })
                    }
                }
                Kirigami.PlaceholderMessage {
                    anchors.centerIn: parent
                    visible: collectionsModel.count === 0
                    text: "No collections"
                }
            }

            Kirigami.CardsListView {
                clip: true
                model: playlistModel
                delegate: Kirigami.AbstractCard {
                    contentItem: ColumnLayout {
                        Layout.leftMargin: Kirigami.Units.largeSpacing
                        Layout.rightMargin: Kirigami.Units.largeSpacing
                        spacing: Kirigami.Units.smallSpacing
                        Controls.Label {
                            text: model.name || "(unnamed playlist)"
                            font.weight: Font.Bold
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                        Controls.Label {
                            text: model.count === 1 ? "1 item" : model.count + " items"
                            color: Kirigami.Theme.disabledTextColor
                            Layout.fillWidth: true
                        }
                    }
                    onClicked: {
                        var pl = playlistModel.get(index)
                        var plItemIds = JSON.parse(pl.itemIds || "[]")
                        var books = []
                        for (var i = 0; i < allItems.length; ++i) {
                            if (plItemIds.indexOf(allItems[i].id) >= 0
                                    || allItems[i].id === pl.id)
                                books.push(allItems[i])
                        }
                        pageStack.push(Qt.resolvedUrl("FilteredBooksPage.qml"), {
                            filterName: pl.name,
                            books: books,
                            filterLibraryId: currentLibraryId
                        })
                    }
                }
                Kirigami.PlaceholderMessage {
                    anchors.centerIn: parent
                    visible: playlistModel.count === 0
                    text: "No playlists"
                }
        }
            Kirigami.CardsListView {
                clip: true
                model: narratorModel
                delegate: Kirigami.AbstractCard {
                    contentItem: ColumnLayout {
                        Layout.leftMargin: Kirigami.Units.largeSpacing
                        Layout.rightMargin: Kirigami.Units.largeSpacing
                        spacing: Kirigami.Units.smallSpacing
                        Controls.Label {
                            text: model.name || "(unknown narrator)"
                            font.weight: Font.Bold
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                        Controls.Label {
                            text: model.count === 1 ? "1 book" : model.count + " books"
                            color: Kirigami.Theme.disabledTextColor
                            Layout.fillWidth: true
                        }
                    }
                    onClicked: {
                        var entry = narratorModel.get(index)
                        var books = []
                        for (var i = 0; i < allItems.length; ++i) {
                            var item = allItems[i]
                            var metadata = (item.media || {}).metadata || {}
                            var nn = metadata.narratorName || ""
                            if (nn === entry.name)
                                books.push(item)
                        }
                        pageStack.push(Qt.resolvedUrl("FilteredBooksPage.qml"), {
                            filterName: entry.name,
                            books: books,
                            filterLibraryId: currentLibraryId
                        })
                    }
                }
                Kirigami.PlaceholderMessage {
                    anchors.centerIn: parent
                    visible: narratorModel.count === 0
                    text: "No narrators"
                }
            }
            }
        }
    }

    Connections {
        target: Api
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
        }
        function onUserProgressData(progressList) {
            progressMap = {}
            for (var i = 0; i < progressList.length; ++i) {
                var p = progressList[i]
                if (p.libraryItemId)
                    progressMap[p.libraryItemId] = p
            }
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

    Component.onCompleted: {
        rebuildContentTabModel()
        Api.emitCachedLibraries()
        Api.fetchLibraries()
    }

    function loadLibrary(libId) {
        if (libId === currentLibraryId || !libId) return
        currentLibraryId = libId
        Api.setCurrentLibraryId(libId)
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

    function doSearch(query) {
        var q = query.toLowerCase().trim()

        searchBooksModel.clear()
        searchSeriesModel.clear()
        searchAuthorsModel.clear()
        searchCollectionsModel.clear()
        searchPlaylistsModel.clear()

        if (q.length === 0) return

        for (var i = 0; i < allItems.length; ++i) {
            var item = allItems[i]
            var media = item.media || {}
            var metadata = media.metadata || {}
            var title = (metadata.title || "").toLowerCase()
            var author = ""
            if (metadata.authorName)
                author = metadata.authorName.toLowerCase()
            else {
                var authors = metadata.authors || []
                author = authors.length > 0 ? (authors[0].name || "").toLowerCase() : ""
            }
            if (title.indexOf(q) >= 0 || author.indexOf(q) >= 0) {
                searchBooksModel.append({
                    id: item.id,
                    name: metadata.title || item.id,
                    author: metadata.authorName
                            || (metadata.authors && metadata.authors.length > 0
                                ? metadata.authors[0].name || "" : ""),
                    isEbook: U.isEbook(item),
                    seriesName: U.extractSeriesName(item),
                    progressText: "",
                    progressDuration: 0,
                    progressPages: 0
                })
            }
        }

        for (var si = 0; si < seriesModel.count; ++si) {
            var s = seriesModel.get(si)
            if (s.name.toLowerCase().indexOf(q) >= 0)
                searchSeriesModel.append({ name: s.name, count: s.count })
        }

        for (var ai = 0; ai < authorModel.count; ++ai) {
            var a = authorModel.get(ai)
            if (a.name.toLowerCase().indexOf(q) >= 0)
                searchAuthorsModel.append({ name: a.name, count: a.count })
        }

        for (var ci = 0; ci < collectionsModel.count; ++ci) {
            var c = collectionsModel.get(ci)
            if (c.name.toLowerCase().indexOf(q) >= 0)
                searchCollectionsModel.append({
                    name: c.name,
                    bookCount: c.bookCount,
                    bookIds: c.bookIds
                })
        }

        for (var pi = 0; pi < playlistModel.count; ++pi) {
            var p = playlistModel.get(pi)
            if (p.name.toLowerCase().indexOf(q) >= 0)
                searchPlaylistsModel.append({
                    name: p.name,
                    count: p.count,
                    itemIds: p.itemIds,
                    id: p.id
                })
        }
    }

    function rebuildContentTabModel() {
        var prevIndex = contentTabs.currentIndex
        contentTabModel.clear()
        contentTabModel.append({ text: "In Progress", iconName: "media-playback-start" })
        contentTabModel.append({ text: "All", iconName: "view-list-details" })
        contentTabModel.append({ text: "Series", iconName: "view-list-tree" })
        contentTabModel.append({ text: "Authors", iconName: "user-properties" })
        contentTabModel.append({ text: "Collections", iconName: "folder" })
        if (isAudiobookLibrary) {
            contentTabModel.append({ text: "Playlists", iconName: "media-playlist-shuffle" })
            contentTabModel.append({ text: "Narrators", iconName: "view-media-artist" })
        }
        if (prevIndex >= 0 && prevIndex < contentTabModel.count)
            contentTabs.currentIndex = prevIndex
        else if (contentTabs.currentIndex >= contentTabModel.count)
            contentTabs.currentIndex = Math.max(0, contentTabModel.count - 1)
    }

    function rebuildModels() {
        var storedProgress = Api.userProgress()
        if (storedProgress && storedProgress.length > 0) {
            var pm = ({})
            for (var pi = 0; pi < storedProgress.length; ++pi) {
                var pp = storedProgress[pi]
                if (pp.libraryItemId)
                    pm[pp.libraryItemId] = pp
            }
            progressMap = pm
        }
        bookModel.clear()
        inProgressBooksModel.clear()
        var bookEntries = []
        var seriesMap = ({})
        var authorMap = ({})
        var narratorMap = ({})
        var inProgressSeriesMap = ({})

        function isBookStarted(item) {
            var p = progressMap[item.id]
            if (!p)
                p = item.userMediaProgress
            if (!p)
                p = ((item.media || {}).progress || {})
            if (U.isEbook(item))
                return ((p.currentPage || 0) > 0 || (p.currentTime || 0) > 0 || (p.ebookProgress || 0) > 0 || (p.progress || 0) > 0) && p.isFinished !== true
            return (p.currentTime || 0) > 0 && p.isFinished !== true
        }

        var hasAudiobooks = false
        for (var i = 0; i < allItems.length; ++i) {
            var item = allItems[i]
            var media = item.media || {}
            var metadata = media.metadata || {}

            if (!hasAudiobooks && Array.isArray(media.audioFiles) && media.audioFiles.length > 0)
                hasAudiobooks = true

            var isEbook = U.isEbook(item)
            var sn = U.extractSeriesName(item)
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

            if (isEbook) {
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
                progressText = Math.round(fraction * 100) + "%"
            } else {
                progressCurrent = p.currentTime || 0
                progressDuration = p.duration || media.duration || 0
                progressText = U.formatDuration(progressCurrent) + " / " + U.formatDuration(progressDuration)
            }

            bookEntries.push({
                id: item.id,
                name: metadata.title || item.id,
                author: U.extractAuthorName(item),
                seriesName: sn,
                isEbook: isEbook,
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

            var an = U.extractAuthorName(item)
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

            if (isBookStarted(item)) {
                inProgressBooksModel.append({
                    id: item.id,
                    name: metadata.title || item.id,
                    author: an,
                    seriesName: sn,
                    isEbook: isEbook,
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
                var hasStarted = isEbook ? ((p.currentPage || 0) > 0 || (p.currentTime || 0) > 0 || (p.ebookProgress || 0) > 0 || (p.progress || 0) > 0) : (p.currentTime || 0) > 0
                if (hasStarted)
                    inProgressSeriesMap[sn].startedCount++
                if (isBookStarted(item))
                    inProgressSeriesMap[sn].inProgressCount++
                inProgressSeriesMap[sn].count++
            }
        }

        bookEntries.sort(function(a, b) { return a.name.localeCompare(b.name) })
        for (var bi = 0; bi < bookEntries.length; ++bi)
            bookModel.append(bookEntries[bi])

        var seriesEntries = []
        for (var sk in seriesMap)
            seriesEntries.push(seriesMap[sk])
        seriesEntries.sort(function(a, b) { return a.name.localeCompare(b.name) })
        seriesModel.clear()
        for (var si = 0; si < seriesEntries.length; ++si)
            seriesModel.append(seriesEntries[si])

        var authorEntries = []
        for (var ak in authorMap)
            authorEntries.push(authorMap[ak])
        authorEntries.sort(function(a, b) { return a.name.localeCompare(b.name) })
        authorModel.clear()
        for (var ai = 0; ai < authorEntries.length; ++ai)
            authorModel.append(authorEntries[ai])

        var narratorEntries = []
        for (var nk in narratorMap)
            narratorEntries.push(narratorMap[nk])
        narratorEntries.sort(function(a, b) { return a.name.localeCompare(b.name) })
        narratorModel.clear()
        for (var ni = 0; ni < narratorEntries.length; ++ni)
            narratorModel.append(narratorEntries[ni])

        inProgressSeriesModel.clear()
        for (var psk in inProgressSeriesMap) {
            var ps = inProgressSeriesMap[psk]
            if (ps.inProgressCount > 0 || (ps.startedCount > 0 && ps.startedCount < ps.count))
                inProgressSeriesModel.append({ name: ps.name, count: ps.count, startedCount: ps.startedCount })
        }

        if (personalizedEntities && personalizedEntities.length > 0) {
            var existingIds = {}
            for (var ei2 = 0; ei2 < inProgressBooksModel.count; ++ei2)
                existingIds[inProgressBooksModel.get(ei2).id] = true
            for (var pi4 = 0; pi4 < personalizedEntities.length; ++pi4) {
                var pe = personalizedEntities[pi4]
                if (existingIds[pe.id]) continue
                var ent = pe.item
                var prog = progressMap[pe.id] || ent.userMediaProgress || ent.mediaProgress
                if (!prog) continue
                var ie2 = U.isEbook(ent)
                var isStarted = ie2
                    ? ((prog.currentPage || 0) > 0 || (prog.currentTime || 0) > 0 || (prog.ebookProgress || 0) > 0 || (prog.progress || 0) > 0) && prog.isFinished !== true
                    : (prog.currentTime || 0) > 0 && prog.isFinished !== true
                if (!isStarted) continue
                var media2 = ent.media || {}
                var meta2 = media2.metadata || {}
                var frac2 = 0
                if (ie2) {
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
                inProgressBooksModel.append({
                    id: pe.id,
                    name: meta2.title || pe.id,
                    author: U.extractAuthorName(ent),
                    seriesName: U.extractSeriesName(ent),
                    isEbook: ie2,
                    progressCurrent: frac2,
                    progressDuration: 1,
                    progressCurrentPage: prog.currentPage || 0,
                    progressTotalPages: prog.totalPages || 0,
                    progressPages: prog.totalPages || 0,
                    progressText: Math.round(frac2 * 100) + "%"
                })
            }
        }

        isAudiobookLibrary = hasAudiobooks || narratorModel.count > 0
    }
}
