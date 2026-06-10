import QtQuick
import QtQuick.Controls 2.15 as Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import abs 1.0

Kirigami.ScrollablePage {
    id: page
    title: bookName || "Book"

    property string bookId: ""
    property string libraryId: ""
    property string bookName: ""
    property string bookAuthor: ""

    property string narratorName: ""
    property string seriesName: ""
    property string descriptionText: ""
    property string publishYear: ""
    property string publisher: ""
    property string language: ""
    property string isbn: ""
    property var genres: []
    property double savedProgress: 0.0
    property double bookDuration: 0.0
    property bool isFinished: false
    property var trackDurationsMs: []
    property int trackCount: 0
    property bool isCaching: false
    property double cacheProgress: 0.0
    property bool isCurrentBook: {
        if (!Api.playerEngine) return false
        var src = String(Api.playerEngine.source)
        return src.indexOf(bookId) >= 0
    }
    property double liveProgress: isCurrentBook && Api.playerEngine && Api.playerEngine.bookDuration > 0
        ? Api.playerEngine.bookPosition / 1000 : savedProgress
    property double liveDuration: isCurrentBook && Api.playerEngine && Api.playerEngine.bookDuration > 0
        ? Api.playerEngine.bookDuration / 1000 : bookDuration

    ColumnLayout {
        width: parent.width
        spacing: Kirigami.Units.largeSpacing

        Kirigami.Card {
            Layout.fillWidth: true
            Layout.maximumWidth: Kirigami.Units.gridUnit * 30
            Layout.alignment: Qt.AlignHCenter

            contentItem: ColumnLayout {
                spacing: Kirigami.Units.largeSpacing

                Image {
                    source: Api.coverUrl(bookId)
                    sourceSize.width: 200
                    sourceSize.height: 200
                    Layout.preferredWidth: 200
                    Layout.preferredHeight: 200
                    Layout.alignment: Qt.AlignHCenter
                    Layout.topMargin: Kirigami.Units.largeSpacing
                    fillMode: Image.PreserveAspectFit

                    Kirigami.Icon {
                        anchors.centerIn: parent
                        source: "audio-x-generic"
                        width: parent.width; height: parent.height
                        visible: parent.status !== Image.Ready
                    }
                }

                Kirigami.Heading {
                    text: bookName
                    level: 2
                    wrapMode: Text.Wrap
                    Layout.fillWidth: true
                    horizontalAlignment: Qt.AlignHCenter
                }

                Item {
                    Layout.fillWidth: true
                    implicitHeight: authorLabel.implicitHeight
                    visible: bookAuthor !== ""

                    Controls.Label {
                        id: authorLabel
                        text: bookAuthor
                        color: Kirigami.Theme.disabledTextColor
                        anchors.centerIn: parent
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        hoverEnabled: true
                        onClicked: pushFilteredBy("author", bookAuthor)
                    }
                }

                Item {
                    Layout.fillWidth: true
                    implicitHeight: seriesLabel.implicitHeight
                    visible: seriesName !== ""

                    Controls.Label {
                        id: seriesLabel
                        text: "Series: " + seriesName
                        color: Kirigami.Theme.disabledTextColor
                        font.italic: true
                        anchors.centerIn: parent
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        hoverEnabled: true
                        onClicked: pushFilteredBy("series", seriesName)
                    }
                }

                Item {
                    Layout.fillWidth: true
                    implicitHeight: narratorLabel.implicitHeight
                    visible: narratorName !== ""

                    Controls.Label {
                        id: narratorLabel
                        text: "Narrated by " + narratorName
                        color: Kirigami.Theme.disabledTextColor
                        anchors.centerIn: parent
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        hoverEnabled: true
                        onClicked: pushFilteredBy("narrator", narratorName)
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: Kirigami.Units.smallSpacing
                    visible: liveDuration > 0

                    Controls.ProgressBar {
                        Layout.fillWidth: true
                        from: 0; to: liveDuration
                        value: isFinished ? liveDuration : liveProgress
                        visible: liveProgress > 0 || isFinished
                    }

                    Controls.Label {
                        text: {
                            if (isFinished) return "Finished"
                            if (liveProgress > 0) return formatDuration(liveProgress) + " of " + formatDuration(liveDuration)
                            return formatDuration(liveDuration)
                        }
                        color: Kirigami.Theme.disabledTextColor
                        font.pointSize: Kirigami.Theme.defaultFont.pointSize - 2
                        Layout.alignment: Qt.AlignHCenter
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignHCenter
                    Layout.maximumWidth: Kirigami.Units.gridUnit * 20
                    spacing: Kirigami.Units.smallSpacing

                    Controls.Button {
                        Layout.fillWidth: true
                        text: {
                            if (isCurrentBook) return Api.playerEngine.playing ? "Pause" : "Play"
                            if (isFinished) return "Replay"
                            if (savedProgress > 0) return "Resume"
                            return "Play"
                        }
                        icon.name: isCurrentBook ? (Api.playerEngine.playing ? "media-playback-pause" : "media-playback-start") : "media-playback-start"
                        onClicked: {
                            if (isCurrentBook && Api.playerEngine.playing)
                                Api.playerEngine.pause()
                            else
                                startPlayback()
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Kirigami.Units.smallSpacing
                        visible: bookId !== ""

                        Controls.Button {
                            id: cacheButton
                            text: {
                                if (isCaching) return "Downloading..."
                                if (cacheProgress >= 1.0) return "Remove cache"
                                return "Cache offline"
                            }
                            icon.name: {
                                if (cacheProgress >= 1.0) return "edit-delete"
                                return "document-save"
                            }
                            enabled: !isCaching
                            Layout.fillWidth: true
                            onClicked: {
                                if (cacheProgress >= 1.0) {
                                    Api.removeCachedItem(bookId)
                                    cacheProgress = 0.0
                                } else if (trackCount > 0) {
                                    isCaching = true
                                    Api.cacheItem(bookId, trackCount)
                                }
                            }
                        }
                    }

                    Controls.ProgressBar {
                        Layout.fillWidth: true
                        visible: isCaching && cacheProgress < 1.0
                        from: 0.0; to: 1.0
                        value: cacheProgress
                    }

                    Controls.Label {
                        Layout.fillWidth: true
                        horizontalAlignment: Qt.AlignHCenter
                        text: {
                            if (isCaching && cacheProgress < 1.0)
                                return Math.round(cacheProgress * trackCount) + " / " + trackCount + " tracks"
                            if (cacheProgress >= 1.0)
                                return "Cached offline"
                            return ""
                        }
                        color: Kirigami.Theme.disabledTextColor
                        font.pointSize: Kirigami.Theme.defaultFont.pointSize - 2
                        visible: text !== ""
                    }
                }
            }
        }

        Component {
            id: filteredBooksComponent
            Kirigami.ScrollablePage {
                property string filterName: ""
                property string filterLibraryId: ""
                property var books: []
                property var seriesNumbers: []

                title: filterName

                Kirigami.CardsListView {
                    model: ListModel { id: filteredModel }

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
                            libraryId: filterLibraryId,
                            bookName: model.name,
                            bookAuthor: model.author
                        })
                    }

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

        Flow {
            Layout.fillWidth: true
            visible: genres.length > 0
            spacing: Kirigami.Units.smallSpacing

            Controls.Label {
                text: "Genres:"
                color: Kirigami.Theme.disabledTextColor
            }

            Repeater {
                model: genres
                Controls.Label {
                    text: modelData + (index < genres.length - 1 ? "," : "")
                    color: Kirigami.Theme.textColor
                }
            }
        }

        GridLayout {
            columns: 2
            Layout.fillWidth: true
            visible: publishYear !== "" || publisher !== "" || language !== "" || isbn !== ""

            Controls.Label { text: "Published:"; color: Kirigami.Theme.disabledTextColor; visible: publishYear !== "" }
            Controls.Label { text: publishYear; visible: publishYear !== "" }

            Controls.Label { text: "Publisher:"; color: Kirigami.Theme.disabledTextColor; visible: publisher !== "" }
            Controls.Label { text: publisher; visible: publisher !== "" }

            Controls.Label { text: "Language:"; color: Kirigami.Theme.disabledTextColor; visible: language !== "" }
            Controls.Label { text: language; visible: language !== "" }

            Controls.Label { text: "ISBN:"; color: Kirigami.Theme.disabledTextColor; visible: isbn !== "" }
            Controls.Label { text: isbn; visible: isbn !== "" }
        }

        Controls.Label {
            text: descriptionText
            visible: text !== ""
            wrapMode: Text.Wrap
            Layout.fillWidth: true
        }

        Kirigami.Heading {
            level: 3
            text: "Tracks"
            visible: tracksModel.count > 0
        }

        Kirigami.CardsListView {
            model: ListModel { id: tracksModel }
            implicitHeight: contentHeight
            interactive: false
            Layout.fillWidth: true

            delegate: Kirigami.AbstractCard {
                contentItem: RowLayout {
                    spacing: Kirigami.Units.smallSpacing
                    Controls.Label {
                        text: model.title || "Track " + (index + 1)
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }
                    Controls.Label {
                        text: model.duration ? formatDuration(model.duration) : ""
                        color: Kirigami.Theme.disabledTextColor
                    }
                    Controls.ToolButton {
                        readonly property bool isCurrentTrack: isCurrentBook
                            && Api.playerEngine
                            && Api.playerEngine.currentTrackIndex === index
                        icon.name: isCurrentTrack && Api.playerEngine.playing
                            ? "media-playback-pause" : "media-playback-start"
                        enabled: !Api.playerLocked
                        onClicked: {
                            var eng = Api.playerEngine
                            if (!eng) return
                            if (isCurrentTrack) {
                                if (eng.playing)
                                    eng.pause()
                                else
                                    eng.play()
                            } else {
                                eng.currentAuthor = bookAuthor
                                eng.currentArtUrl = Api.coverUrl(bookId)
                                eng.setBookInfo(bookName, index, trackDurationsMs)
                                eng.currentTrackName = model.title || "Track " + (index + 1)
                                eng.source = Api.playbackUrl(bookId, index)
                                eng.play()
                            }
                        }
                    }
                }
            }
        }
    }

    Timer {
        id: progressTimer
        interval: Math.max(1000, Api.progressInterval * 1000)
        repeat: true
        running: true
        onTriggered: {
            var eng = Api.playerEngine
            if (eng && eng.playing && eng.duration > 0)
                Api.updateProgress(bookId, eng.bookPosition / 1000, eng.bookDuration / 1000, -1)
        }
    }

    Connections {
        target: Api
        function onProgressIntervalChanged() {
            progressTimer.interval = Math.max(1000, Api.progressInterval * 1000)
        }
    }

    Connections {
        target: Api
        function onItemFetched(item) {
            var media = item.media || {}
            var metadata = media.metadata || {}

            bookName = metadata.title || bookName
            bookAuthor = metadata.authorName || bookAuthor
            narratorName = metadata.narratorName || ""
            seriesName = metadata.seriesName || ""
            descriptionText = metadata.description || ""
            publishYear = metadata.publishedYear ? String(metadata.publishedYear) : ""
            publisher = metadata.publisher || ""
            language = metadata.language || ""
            isbn = metadata.isbn || ""
            genres = metadata.genres || []

            var userProgress = item.userMediaProgress || {}
            var progress = userProgress.currentTime !== undefined ? userProgress : (media.progress || {})
            console.log("BookDetailPage.onItemFetched: currentTime=", progress.currentTime,
                        "duration=", progress.duration, "media.duration=", media.duration,
                        "userMediaProgress=", item.userMediaProgress ? "present" : "absent")
            savedProgress = progress.currentTime || 0
            bookDuration = media.duration || progress.duration || 0
            isFinished = progress.isFinished || false

            var tracks = media.audioFiles || []
            var durs = []
            tracksModel.clear()
            for (var i = 0; i < tracks.length; ++i) {
                var track = tracks[i]
                var tMeta = track.metadata || {}
                var dur = track.duration || 0
                durs.push(dur * 1000)
                tracksModel.append({
                    title: tMeta.filename || "Track " + (i + 1),
                    duration: dur
                })
            }
            trackDurationsMs = durs
            trackCount = tracks.length
            cacheProgress = Api.itemCacheProgress(bookId)
            isCaching = cacheProgress > 0.0 && cacheProgress < 1.0
        }
    }

    Connections {
        target: Api
        function onMediaCacheItemProgress(itemId, progress) {
            if (itemId === bookId) {
                cacheProgress = progress
                isCaching = progress < 1.0
            }
        }
        function onMediaCacheTrackCached(itemId, trackIndex) {
            if (itemId === bookId)
                cacheProgress = Api.itemCacheProgress(bookId)
        }
        function onMediaCacheItemCached(itemId) {
            if (itemId === bookId) {
                cacheProgress = 1.0
                isCaching = false
            }
        }
        function onMediaCacheCleared() {
            cacheProgress = 0.0
            isCaching = false
        }
    }

    Connections {
        target: Api
        function onUserProgressData(progressData) {
            applyServerProgress()
        }
    }

    Connections {
        target: Api
        function onMediaCacheDownloadError(itemId, trackIndex, error) {
            if (itemId === bookId) {
                isCaching = false
                cacheProgress = Api.itemCacheProgress(bookId)
                console.warn("Cache error for track", trackIndex, ":", error)
            }
        }
    }

    function applyServerProgress() {
        var up = Api.userProgress()
        for (var i = 0; i < up.length; ++i) {
            if (up[i].libraryItemId === bookId) {
                var serverTime = up[i].currentTime || 0
                var cachedTime = savedProgress
                console.log("BookDetailPage.applyServerProgress: server=", serverTime,
                            "cached=", cachedTime)
                if (serverTime > cachedTime) {
                    savedProgress = serverTime
                    bookDuration = up[i].duration || bookDuration
                    isFinished = up[i].isFinished || false
                }
                break
            }
        }
    }

    Component.onCompleted: {
        Api.emitCachedItem(bookId)
        Api.fetchItem(bookId, libraryId)
        applyServerProgress()
    }

    function startPlayback() {
        var eng = Api.playerEngine
        if (!eng) return
        var startTrack = 0
        var seekPos = 0

        if (savedProgress > 0 && !isFinished) {
            var cum = 0
            for (var i = 0; i < trackDurationsMs.length; ++i) {
                var td = trackDurationsMs[i] / 1000
                if (cum + td > savedProgress) {
                    startTrack = i
                    seekPos = (savedProgress - cum) * 1000
                    break
                }
                cum += td
            }
        }

        eng.currentBookId = bookId
        eng.currentAuthor = bookAuthor
        eng.currentArtUrl = Api.coverUrl(bookId)
        eng.setBookInfo(bookName, startTrack, trackDurationsMs)
        var trackName = "Track " + (startTrack + 1)
        if (tracksModel.count > startTrack) {
            var entry = tracksModel.get(startTrack)
            if (entry && entry.title) trackName = entry.title
        }
        eng.currentTrackName = trackName
        eng.source = Api.playbackUrl(bookId, startTrack)
        eng.play()

        if (seekPos > 0) {
            resumeSeekTimer.seekPos = seekPos
            resumeSeekTimer.start()
        }
    }

    Timer {
        id: resumeSeekTimer
        interval: 500
        repeat: false
        property double seekPos: 0
        onTriggered: {
            var eng = Api.playerEngine
            if (eng && eng.seekable) {
                eng.seek(seekPos)
            } else {
                resumeSeekTimer.start()
            }
        }
    }

    function stripSeriesNumber(name) {
        return name.replace(/\s*#[\w.,]+\s*$/, "")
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

    function pushFilteredBy(field, rawValue) {
        var value = field === "series" ? stripSeriesNumber(rawValue) : rawValue
        var allItems = Api.currentLibraryItems()
        var matched = []
        for (var i = 0; i < allItems.length; ++i) {
            var item = allItems[i]
            var media = item.media || {}
            var metadata = media.metadata || {}
            var match = false
            if (field === "author") {
                var an = metadata.authorName || ""
                if (!an) {
                    var authors = metadata.authors || []
                    an = authors.length > 0 ? authors[0].name || "" : ""
                }
                match = an === value
            } else if (field === "series") {
                var sn = stripSeriesNumber(metadata.seriesName || "")
                match = sn === value
            } else if (field === "narrator") {
                var nn = metadata.narratorName || ""
                match = nn === value
            }
            if (match)
                matched.push(item)
        }
        var numbers = []
        if (field === "series") {
            matched.sort(seriesNumberCompare)
            for (var i = 0; i < matched.length; ++i)
                numbers.push(extractSeriesNumber(matched[i]))
        }
        pageStack.push(filteredBooksComponent, {
            filterName: value,
            filterLibraryId: libraryId,
            books: matched,
            seriesNumbers: numbers
        })
    }

    function formatDuration(secs) {
        var h = Math.floor(secs / 3600)
        var m = Math.floor((secs % 3600) / 60)
        var s = Math.floor(secs % 60)
        if (h > 0)
            return h + ":" + (m < 10 ? "0" : "") + m + ":" + (s < 10 ? "0" : "") + s
        return m + ":" + (s < 10 ? "0" : "") + s
    }
}
