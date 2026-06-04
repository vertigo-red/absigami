import QtQuick
import QtQuick.Controls 2.15 as Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import abs 1.0

Kirigami.Page {
    id: page
    title: "Absigami"

    property var allItems: []
    property string currentLibraryId: ""
    property bool isLoading: true
    property int pendingRequests: 0
    property bool searchVisible: false
    property var progressMap: ({})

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
    ListModel { id: inProgressBooksModel }
    ListModel { id: inProgressSeriesModel }
    ListModel { id: searchBooksModel }
    ListModel { id: searchSeriesModel }
    ListModel { id: searchAuthorsModel }
    ListModel { id: searchCollectionsModel }
    ListModel { id: searchPlaylistsModel }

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
                        source: "audio-x-generic"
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
                        text: formatTimeShort(model.progressCurrent) + " / " + formatTimeShort(model.progressDuration)
                        color: Kirigami.Theme.disabledTextColor
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                        font.pointSize: Kirigami.Theme.defaultFont.pointSize - 2
                        visible: model.progressDuration > 0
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

    Component {
        id: filteredBooksComponent
        Kirigami.ScrollablePage {
            property string filterName: ""
            property var books: []
            property var seriesNumbers: []

            title: filterName

            Kirigami.CardsListView {
                model: ListModel { id: filteredModel }
                delegate: bookDelegate

                Kirigami.PlaceholderMessage {
                    anchors.centerIn: parent
                    visible: filteredModel.count === 0
                    text: "No books"
                }
            }

            Component.onCompleted: {
                for (var i = 0; i < books.length; ++i) {
                    var item = books[i]
                    var media = item.media || {}
                    var metadata = media.metadata || {}
                    var an = metadata.authorName || ""
                    if (!an) {
                        var authors = metadata.authors || []
                        an = authors.length > 0 ? authors[0].name || "" : ""
                    }
                    var p = progressMap[item.id] || ((item.media || {}).progress || {})
                    filteredModel.append({
                        id: item.id,
                        name: metadata.title || item.id,
                        author: an,
                        number: seriesNumbers.length > i ? seriesNumbers[i] : "",
                        seriesName: extractSeriesName(item),
                        progressCurrent: p.currentTime || 0,
                        progressDuration: p.duration || media.duration || 0
                    })
                }
            }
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
                Controls.TabButton { text: model.name || "Library" }
            }

            onCurrentIndexChanged: {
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
            Controls.TabButton { text: "In Progress" }
            Controls.TabButton { text: "All" }
            Controls.TabButton { text: "Series" }
            Controls.TabButton { text: "Authors" }
            Controls.TabButton { text: "Playlists" }
            Controls.TabButton { text: "Collections" }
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

            Controls.TextField {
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
                                var books = []
                                for (var i = 0; i < allItems.length; ++i) {
                                    var item = allItems[i]
                                    var sn = extractSeriesName(item)
                                    if (sn === model.name)
                                        books.push(item)
                                }
                                books.sort(seriesNumberCompare)
                                var numbers = []
                                for (var i = 0; i < books.length; ++i)
                                    numbers.push(extractSeriesNumber(books[i]))
                                pageStack.push(filteredBooksComponent, {
                                    filterName: model.name,
                                    books: books,
                                    seriesNumbers: numbers
                                })
                            }
                        }
                    }

                    Kirigami.Heading {
                        text: "Authors"
                        level: 3
                        visible: searchAuthorsModel.count > 0
                        topPadding: Kirigami.Units.largeSpacing
                        leftPadding: Kirigami.Units.largeSpacing
                        rightPadding: Kirigami.Units.largeSpacing
                        bottomPadding: Kirigami.Units.smallSpacing
                    }

                    Repeater {
                        model: searchAuthorsModel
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
                                var books = []
                                for (var i = 0; i < allItems.length; ++i) {
                                    var item = allItems[i]
                                    var metadata = (item.media || {}).metadata || {}
                                    var an = metadata.authorName || ""
                                    if (!an) {
                                        var authors = metadata.authors || []
                                        an = authors.length > 0 ? authors[0].name || "" : ""
                                    }
                                    if (an === model.name)
                                        books.push(item)
                                }
                                pageStack.push(filteredBooksComponent, {
                                    filterName: model.name,
                                    books: books
                                })
                            }
                        }
                    }

                    Kirigami.Heading {
                        text: "Collections"
                        level: 3
                        visible: searchCollectionsModel.count > 0
                        topPadding: Kirigami.Units.largeSpacing
                        leftPadding: Kirigami.Units.largeSpacing
                        rightPadding: Kirigami.Units.largeSpacing
                        bottomPadding: Kirigami.Units.smallSpacing
                    }

                    Repeater {
                        model: searchCollectionsModel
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
                                    text: model.booksCount === 1 ? "1 book" : model.booksCount + " books"
                                    color: Kirigami.Theme.disabledTextColor
                                    Layout.fillWidth: true
                                }
                            }
                            onClicked: {
                                var mBooks = model.books || []
                                var bookIds = []
                                for (var bi = 0; bi < mBooks.length; ++bi)
                                    bookIds.push(mBooks[bi].id)
                                var books = []
                                for (var i = 0; i < allItems.length; ++i) {
                                    if (bookIds.indexOf(allItems[i].id) >= 0)
                                        books.push(allItems[i])
                                }
                                pageStack.push(filteredBooksComponent, {
                                    filterName: model.name,
                                    books: books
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
                                var plItemIds = (model.items || []).map(function(i) { return i.libraryItemId })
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
                        model: inProgressBooksModel
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        delegate: Kirigami.AbstractCard {
                            width: inProgressColumn.width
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
                                        source: "audio-x-generic"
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
                                        text: formatTimeShort(model.progressCurrent) + " / " + formatTimeShort(model.progressDuration)
                                        color: Kirigami.Theme.disabledTextColor
                                        elide: Text.ElideRight
                                        Layout.fillWidth: true
                                        font.pointSize: Kirigami.Theme.defaultFont.pointSize - 2
                                        visible: model.progressDuration > 0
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
                        model: inProgressSeriesModel
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        delegate: Kirigami.AbstractCard {
                            width: inProgressColumn.width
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
                                    text: model.startedCount + " of " + model.count + " books started"
                                    color: Kirigami.Theme.disabledTextColor
                                    Layout.fillWidth: true
                                }
                            }
                            onClicked: {
                                var entry = inProgressSeriesModel.get(index)
                                var books = []
                                for (var i = 0; i < allItems.length; ++i) {
                                    var item = allItems[i]
                                    var sn = extractSeriesName(item)
                                    if (sn === entry.name)
                                        books.push(item)
                                }
                                books.sort(seriesNumberCompare)
                                var numbers = []
                                for (var i = 0; i < books.length; ++i)
                                    numbers.push(extractSeriesNumber(books[i]))
                                pageStack.push(filteredBooksComponent, {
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
                model: bookModel
                delegate: bookDelegate
                Kirigami.PlaceholderMessage {
                    anchors.centerIn: parent
                    visible: bookModel.count === 0
                    text: "No books in this library"
                }
            }

            Kirigami.CardsListView {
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
                            var sn = extractSeriesName(item)
                            if (sn === entry.name)
                                books.push(item)
                        }
                        books.sort(seriesNumberCompare)
                        var numbers = []
                        for (var i = 0; i < books.length; ++i)
                            numbers.push(extractSeriesNumber(books[i]))
                        pageStack.push(filteredBooksComponent, {
                            filterName: entry.name,
                            books: books,
                            seriesNumbers: numbers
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
                        pageStack.push(filteredBooksComponent, {
                            filterName: entry.name,
                            books: books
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
                        var plItemIds = (pl.items || []).map(function(i) { return i.libraryItemId })
                        for (var i = 0; i < allItems.length; ++i) {
                            var item = allItems[i]
                            if (plItemIds.indexOf(item.id) >= 0
                                    || item.id === pl.id) {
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
                Kirigami.PlaceholderMessage {
                    anchors.centerIn: parent
                    visible: playlistModel.count === 0
                    text: "No playlists"
                }
            }

            Kirigami.CardsListView {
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
                        pageStack.push(filteredBooksComponent, {
                            filterName: coll.name,
                            books: books
                        })
                    }
                }
                Kirigami.PlaceholderMessage {
                    anchors.centerIn: parent
                    visible: collectionsModel.count === 0
                    text: "No collections"
                }
        }
            }
        }
    }

    Connections {
        target: Api
        function onLibrariesFetched(libs) {
            libModel.clear()
            for (var i = 0; i < libs.length; ++i)
                libModel.append(libs[i])
            if (libModel.count > 0) {
                libraryTabs.currentIndex = 0
            } else {
                currentLibraryId = ""
            }
        }
        function onLibraryItemsFetched(items) {
            allItems = items
            pendingRequests--
            if (pendingRequests <= 0) isLoading = false
            rebuildModels()
        }
        function onPlaylistsFetched(playlists) {
            pendingRequests--
            if (pendingRequests <= 0) isLoading = false
            playlistModel.clear()
            for (var i = 0; i < playlists.length; ++i) {
                var pl = playlists[i]
                playlistModel.append({
                    id: pl.id,
                    name: pl.name || "Playlist " + (i + 1),
                    count: (pl.items || []).length,
                    items: pl.items || []
                })
            }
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
        }
        function onRequestError(msg) {
            console.warn("API error:", msg)
        }
        function onUserProgressData(progressList) {
            console.log("onUserProgressData: entries=", progressList.length)
            progressMap = {}
            for (var i = 0; i < progressList.length; ++i) {
                var p = progressList[i]
                if (p.libraryItemId)
                    progressMap[p.libraryItemId] = p
            }
            rebuildModels()
        }
    }

    Component.onCompleted: {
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
        pendingRequests = 3
        isLoading = true
        Api.fetchLibraryItems(libId)
        Api.fetchPlaylists()
        Api.fetchCollections(libId)
    }

    function forceSync() {
        if (!currentLibraryId) return
        pendingRequests = 3
        isLoading = true
        Api.fetchLibraryItems(currentLibraryId)
        Api.fetchPlaylists()
        Api.fetchCollections(currentLibraryId)
    }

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

    function formatTimeShort(secs) {
        if (!secs || secs <= 0) return "0:00"
        var h = Math.floor(secs / 3600)
        var m = Math.floor((secs % 3600) / 60)
        var s = Math.floor(secs % 60)
        if (h > 0)
            return h + ":" + (m < 10 ? "0" : "") + m + ":" + (s < 10 ? "0" : "") + s
        return m + ":" + (s < 10 ? "0" : "") + s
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
                                ? metadata.authors[0].name || "" : "")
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
                    items: p.items || [],
                    id: p.id
                })
        }
    }

    function rebuildModels() {
        var storedProgress = Api.userProgress()
        console.log("rebuildModels: storedProgress=", storedProgress ? storedProgress.length : "null")
        if (storedProgress && storedProgress.length > 0) {
            console.log("rebuildModels: first libraryItemId=", storedProgress[0].libraryItemId, "currentTime=", storedProgress[0].currentTime)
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
        var inProgressSeriesMap = ({})

        function extractAuthorName(item) {
            var metadata = (item.media || {}).metadata || {}
            if (metadata.authorName) return metadata.authorName
            var authors = metadata.authors || []
            return authors.length > 0 ? authors[0].name || "" : ""
        }

        function isBookStarted(item) {
            var p = progressMap[item.id]
            if (!p)
                p = ((item.media || {}).progress || {})
            return (p.currentTime || 0) > 0 || p.isFinished === true
        }

        for (var i = 0; i < allItems.length; ++i) {
            var item = allItems[i]
            var media = item.media || {}
            var metadata = media.metadata || {}

            var sn = extractSeriesName(item)
            var p = progressMap[item.id]
            if (!p)
                p = ((item.media || {}).progress || {})
            var progressCurrent = p.currentTime || 0
            var progressDuration = p.duration || media.duration || 0

            bookEntries.push({
                id: item.id,
                name: metadata.title || item.id,
                author: extractAuthorName(item),
                seriesName: sn,
                progressCurrent: progressCurrent,
                progressDuration: progressDuration
            })

            if (sn) {
                if (!seriesMap[sn])
                    seriesMap[sn] = { name: sn, count: 0 }
                seriesMap[sn].count++
            }

            var an = extractAuthorName(item)
            if (an) {
                if (!authorMap[an])
                    authorMap[an] = { name: an, count: 0 }
                authorMap[an].count++
            }

            if (isBookStarted(item)) {
                inProgressBooksModel.append({
                    id: item.id,
                    name: metadata.title || item.id,
                    author: an,
                    seriesName: sn,
                    progressCurrent: progressCurrent,
                    progressDuration: progressDuration
                })

                if (sn) {
                    if (!inProgressSeriesMap[sn])
                        inProgressSeriesMap[sn] = { name: sn, count: 0, startedCount: 0 }
                    inProgressSeriesMap[sn].startedCount++
                }
            }

            if (sn) {
                if (!inProgressSeriesMap[sn])
                    inProgressSeriesMap[sn] = { name: sn, count: 0, startedCount: 0 }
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

        inProgressSeriesModel.clear()
        for (var psk in inProgressSeriesMap) {
            var ps = inProgressSeriesMap[psk]
            if (ps.startedCount > 0 && ps.startedCount < ps.count)
                inProgressSeriesModel.append({ name: ps.name, count: ps.count, startedCount: ps.startedCount })
        }
        console.log("rebuildModels done: inProgressBooks=", inProgressBooksModel.count)
    }
}
