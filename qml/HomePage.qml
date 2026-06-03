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

    actions: [
        Kirigami.Action {
            icon.name: "system-log-out"
            text: "Logout"
            onTriggered: {
                Api.clearPersistedCredentials()
                Api.logout()
                pageStack.clear()
                pageStack.push(Qt.resolvedUrl("LoginPage.qml"))
            }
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
                        text: model.author || "Unknown author"
                        color: Kirigami.Theme.disabledTextColor
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }
                }
            }
            onClicked: pageStack.push(Qt.resolvedUrl("BookDetailPage.qml"), {
                bookId: model.id,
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
                    filteredModel.append({
                        id: item.id,
                        name: metadata.title || item.id,
                        author: an,
                        number: seriesNumbers.length > i ? seriesNumbers[i] : ""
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
            Controls.TabButton { text: "In Progress" }
            Controls.TabButton { text: "All" }
            Controls.TabButton { text: "Series" }
            Controls.TabButton { text: "Authors" }
            Controls.TabButton { text: "Playlists" }
            Controls.TabButton { text: "Collections" }
        }

        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            StackLayout {
                currentIndex: contentTabs.currentIndex
                anchors.fill: parent

                Flickable {
                    id: inProgressFlickable
                    contentHeight: inProgressColumn.height
                    clip: true

                    Column {
                        id: inProgressColumn
                        width: parent.width

                        Kirigami.Heading {
                            text: "Started Books"
                            level: 2
                            topPadding: Kirigami.Units.largeSpacing
                            leftPadding: Kirigami.Units.largeSpacing
                            rightPadding: Kirigami.Units.largeSpacing
                            bottomPadding: Kirigami.Units.smallSpacing
                        }

                        ListView {
                            model: inProgressBooksModel
                            interactive: false
                            height: contentHeight
                            spacing: 0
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
                                            text: model.author || "Unknown author"
                                            color: Kirigami.Theme.disabledTextColor
                                            elide: Text.ElideRight
                                            Layout.fillWidth: true
                                        }
                                    }
                                }
                                onClicked: pageStack.push(Qt.resolvedUrl("BookDetailPage.qml"), {
                                    bookId: model.id,
                                    bookName: model.name,
                                    bookAuthor: model.author
                                })
                            }
                        }

                        Item { height: Kirigami.Units.largeSpacing; width: parent.width }

                        Kirigami.Separator { width: parent.width }

                        Item { height: Kirigami.Units.largeSpacing; width: parent.width }

                        Kirigami.Heading {
                            text: "Series with Unstarted Books"
                            level: 2
                            leftPadding: Kirigami.Units.largeSpacing
                            rightPadding: Kirigami.Units.largeSpacing
                            bottomPadding: Kirigami.Units.smallSpacing
                        }

                        ListView {
                            model: inProgressSeriesModel
                            interactive: false
                            height: contentHeight
                            spacing: 0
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
                            anchors.horizontalCenter: parent.horizontalCenter
                            visible: inProgressBooksModel.count === 0 && inProgressSeriesModel.count === 0
                            text: "No in-progress books"
                        }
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
                            text: (model.books || []).length === 1 ? "1 book" : (model.books || []).length + " books"
                            color: Kirigami.Theme.disabledTextColor
                            Layout.fillWidth: true
                        }
                    }
                    onClicked: {
                        var coll = collectionsModel.get(index)
                        var collBooks = coll.books || []
                        pageStack.push(filteredBooksComponent, {
                            filterName: coll.name,
                            books: collBooks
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

        Rectangle {
                anchors.fill: parent
                visible: page.isLoading
                color: Kirigami.Theme.backgroundColor

                ColumnLayout {
                    anchors.centerIn: parent
                    spacing: Kirigami.Units.largeSpacing
                    Controls.BusyIndicator {
                        running: true
                        Layout.alignment: Qt.AlignHCenter
                    }
                    Controls.Label {
                        text: "Loading..."
                        Layout.alignment: Qt.AlignHCenter
                        color: Kirigami.Theme.disabledTextColor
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
            for (var i = 0; i < collections.length; ++i) {
                var coll = collections[i]
                collectionsModel.append({
                    id: coll.id,
                    name: coll.name || "Collection " + (i + 1),
                    books: coll.books || []
                })
            }
        }
        function onRequestError(msg) {
            console.warn("API error:", msg)
        }
    }

    Component.onCompleted: {
        Api.fetchLibraries()
    }

    function loadLibrary(libId) {
        if (libId === currentLibraryId || !libId) return
        currentLibraryId = libId
        pendingRequests = 3
        isLoading = true
        Api.fetchLibraryItems(libId)
        Api.fetchPlaylists()
        Api.fetchCollections(libId)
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

    function rebuildModels() {
        bookModel.clear()
        inProgressBooksModel.clear()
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
            var progress = (item.media || {}).progress || {}
            return (progress.currentTime || 0) > 0 || progress.isFinished === true
        }

        for (var i = 0; i < allItems.length; ++i) {
            var item = allItems[i]
            var media = item.media || {}
            var metadata = media.metadata || {}

            var rawSn = metadata.seriesName
            var rawSeries = metadata.series
            if (rawSn || (Array.isArray(rawSeries) && rawSeries.length > 0)) {
                var seriesNames = ""
                if (Array.isArray(rawSeries)) {
                    for (var si = 0; si < rawSeries.length; si++) {
                        if (si > 0) seriesNames += ", "
                        seriesNames += rawSeries[si].name || "?"
                    }
                }
                console.log("DEBUG: title=" + (metadata.title || "?") + " | seriesName=" + rawSn + " | series=[" + seriesNames + "]")
            }

            bookModel.append({
                id: item.id,
                name: metadata.title || item.id,
                author: extractAuthorName(item)
            })

            var sn = extractSeriesName(item)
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
                    author: an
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

        seriesModel.clear()
        for (var sk in seriesMap)
            seriesModel.append(seriesMap[sk])

        authorModel.clear()
        for (var ak in authorMap)
            authorModel.append(authorMap[ak])

        inProgressSeriesModel.clear()
        for (var psk in inProgressSeriesMap) {
            var ps = inProgressSeriesMap[psk]
            if (ps.startedCount > 0 && ps.startedCount < ps.count)
                inProgressSeriesModel.append({ name: ps.name, count: ps.count, startedCount: ps.startedCount })
        }
    }
}
