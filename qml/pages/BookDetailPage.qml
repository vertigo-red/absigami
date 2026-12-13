import QtCore
import QtQuick
import QtQuick.Controls 2.15 as Controls
import QtQuick.Dialogs
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../js/BookUtils.js" as U

Kirigami.ScrollablePage {
    id: page
    title: bookName || qsTr("Book")

    property string bookId: ""
    property string libraryId: ""
    property string bookName: ""
    property string bookAuthor: ""

    property bool isEbook: false
    property string bookFormat: ""
    property int currentPage: 0
    property int totalPages: 0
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
    property int pendingSaveIndex: -1
    property var exportStates: ({})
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
                    id: coverImage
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
                        source: isEbook ? "x-office-document" : "audio-x-generic"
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
                        text: qsTr("Series: %1").arg(seriesName)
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
                        text: qsTr("Narrated by %1").arg(narratorName)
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
                    visible: isEbook ? totalPages > 0 : liveDuration > 0

                    Controls.ProgressBar {
                        Layout.fillWidth: true
                        from: 0; to: 1
                        value: isFinished ? 1 : (isEbook ? currentPage / totalPages : (liveDuration > 0 ? liveProgress / liveDuration : 0))
                        visible: isEbook ? currentPage > 0 || isFinished : liveProgress > 0 || isFinished
                    }

                    Controls.Label {
                        text: {
                            if (isFinished) return qsTr("Finished")
                            if (isEbook) return Math.round(currentPage / totalPages * 100) + "%"
                            if (liveProgress > 0) return qsTr("%1 of %2").arg(U.formatDuration(liveProgress)).arg(U.formatDuration(liveDuration))
                            return U.formatDuration(liveDuration)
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
                    visible: bookId !== ""

                    Controls.Button {
                        Layout.fillWidth: true
                        visible: isEbook
                        text: qsTr("Read")
                        icon.name: "x-office-document"
                        onClicked: {
                            applyServerProgress()
                            pageStack.push(Qt.resolvedUrl("BookReaderPage.qml"), {
                                bookId: bookId,
                                bookName: bookName,
                                currentPage: currentPage,
                                totalPages: totalPages,
                                requestedFormat: bookFormat
                            })
                        }
                    }

                    Controls.Button {
                        Layout.fillWidth: true
                        visible: !isEbook
                        text: {
                            if (isCurrentBook) return Api.playerEngine.playing ? qsTr("Pause") : qsTr("Play")
                            if (isFinished) return qsTr("Replay")
                            if (savedProgress > 0) return qsTr("Resume")
                            return qsTr("Play")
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
                            text: {
                                if (isCaching) return qsTr("Downloading...")
                                if (cacheProgress >= 1.0) return qsTr("Remove cache")
                                return qsTr("Cache offline")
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
                        visible: text !== ""
                        text: {
                            if (isCaching && cacheProgress < 1.0)
                                return Math.round(cacheProgress * trackCount) + " / " + trackCount + (isEbook ? qsTr(" files") : qsTr(" tracks"))
                            if (cacheProgress >= 1.0)
                                return qsTr("Cached offline")
                            return ""
                        }
                        color: Kirigami.Theme.disabledTextColor
                        font.pointSize: Kirigami.Theme.defaultFont.pointSize - 2
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Kirigami.Units.smallSpacing
                        visible: bookId !== ""

                        Controls.Button {
                            text: qsTr("Open in Web")
                            icon.name: "globe"
                            Layout.fillWidth: true
                            onClicked: Qt.openUrlExternally(AppSettings.serverUrl + AppSettings.webPath + "/item/" + bookId)
                        }
                    }
                }
            }
        }

        Flow {
            Layout.fillWidth: true
            visible: genres.length > 0
            spacing: Kirigami.Units.smallSpacing

            Controls.Label {
                text: qsTr("Genres:")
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

            Controls.Label { text: qsTr("Published:"); color: Kirigami.Theme.disabledTextColor; visible: publishYear !== "" }
            Controls.Label { text: publishYear; visible: publishYear !== "" }

            Controls.Label { text: qsTr("Publisher:"); color: Kirigami.Theme.disabledTextColor; visible: publisher !== "" }
            Controls.Label { text: publisher; visible: publisher !== "" }

            Controls.Label { text: qsTr("Language:"); color: Kirigami.Theme.disabledTextColor; visible: language !== "" }
            Controls.Label { text: language; visible: language !== "" }

            Controls.Label { text: qsTr("ISBN:"); color: Kirigami.Theme.disabledTextColor; visible: isbn !== "" }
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
            text: isEbook ? qsTr("Files") : qsTr("Tracks")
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
                        text: model.title || (isEbook ? qsTr("Ebook %1").arg(index + 1) : qsTr("Track %1").arg(index + 1))
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }
                    Controls.Label {
                        text: !isEbook && model.duration ? U.formatDuration(model.duration) : ""
                        color: Kirigami.Theme.disabledTextColor
                    }
                    Controls.ToolButton {
                        visible: !isEbook
                        readonly property bool isCurrentTrack: isCurrentBook
                            && Api.playerEngine
                            && Api.playerEngine.currentTrackIndex === index
                        icon.name: isCurrentTrack && Api.playerEngine.playing
                            ? "media-playback-pause" : "media-playback-start"
                        enabled: !AppSettings.playerLocked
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
                                eng.currentTrackName = model.title || qsTr("Track %1").arg(index + 1)
                                eng.source = Api.playbackUrl(bookId, index)
                                eng.play()
                            }
                        }
                    }
                    Controls.ToolButton {
                        visible: isEbook
                        icon.name: "x-office-document"
                        onClicked: {
                            applyServerProgress()
                            pageStack.push(Qt.resolvedUrl("BookReaderPage.qml"), {
                                bookId: bookId,
                                bookName: bookName,
                                currentPage: currentPage,
                                totalPages: totalPages,
                                requestedFormat: bookFormat
                            })
                        }
                    }
                    Controls.Label {
                        visible: index in exportStates
                        text: {
                            var s = exportStates[index]
                            if (!s) return ""
                            return s.totalBytes > 0
                                ? U.formatBytes(s.bytesReceived) + " / " + U.formatBytes(s.totalBytes)
                                : ""
                        }
                        color: Kirigami.Theme.disabledTextColor
                        font.pointSize: Kirigami.Theme.defaultFont.pointSize - 2
                    }
                    Controls.ProgressBar {
                        visible: index in exportStates
                        Layout.preferredWidth: Kirigami.Units.gridUnit * 4
                        from: 0.0; to: 1.0
                        value: {
                            var s = exportStates[index]
                            return s && s.totalBytes > 0 ? s.bytesReceived / s.totalBytes : 0.0
                        }
                    }
                    Controls.ToolButton {
                        icon.name: (index in exportStates) ? "view-refresh" : "document-save-as"
                        visible: Api.canDownload
                        enabled: !(index in exportStates) && bookId !== ""
                        Controls.ToolTip.text: qsTr("Save file")
                        onClicked: {
                            page.pendingSaveIndex = index
                            saveDialog.selectedFile = saveDialog.suggestedFileUrl(
                                model.title || (isEbook ? qsTr("Ebook %1").arg(index + 1) : qsTr("Track %1").arg(index + 1)))
                            saveDialog.open()
                        }
                    }
                }
            }
        }
    }

    FileDialog {
        id: saveDialog
        title: qsTr("Save file")
        fileMode: FileDialog.SaveFile
        currentFolder: StandardPaths.standardLocations(StandardPaths.DownloadLocation)[0]
        function suggestedFileUrl(name) {
            var folder = String(currentFolder).replace(/^file:\/\//, "").replace(/\/$/, "")
            var safe = U.safeFileName(name)
            return "file://" + folder + "/" + safe.split("/").map(encodeURIComponent).join("/")
        }
        onAccepted: {
            var idx = page.pendingSaveIndex
            var copy = {}
            var old = page.exportStates
            for (var k in old) copy[k] = old[k]
            copy[idx] = { bytesReceived: 0, totalBytes: 0 }
            page.exportStates = copy
            Api.exportItemFile(bookId, idx, String(selectedFile))
        }
    }

    Timer {
        id: progressTimer
        interval: Math.max(1000, AppSettings.progressInterval * 1000)
        repeat: true
        running: bookId !== ""
        onTriggered: {
            if (isEbook) {
                if (currentPage > 0)
                    Api.updateProgress(bookId, 0, 0, -1, currentPage, totalPages)
            } else {
                var eng = Api.playerEngine
                if (eng && eng.playing && eng.duration > 0)
                    Api.updateProgress(bookId, eng.bookPosition / 1000, eng.bookDuration / 1000, -1)
            }
        }
    }

    Connections {
        target: AppSettings
        function onProgressIntervalChanged() {
            progressTimer.interval = Math.max(1000, AppSettings.progressInterval * 1000)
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
            var progress = userProgress.currentTime !== undefined || userProgress.currentPage !== undefined || userProgress.ebookProgress !== undefined || userProgress.progress !== undefined ? userProgress : (media.progress || {})

            isEbook = U.isEbook(item)
            if (isEbook) {
                bookFormat = media.ebookFormat || ""
                if (bookFormat === "") {
                    var firstFile = (media.ebookFiles && media.ebookFiles.length > 0)
                        ? media.ebookFiles[0] : (media.ebookFile || {})
                    var fname = (firstFile.metadata && firstFile.metadata.filename) || ""
                    if (fname.indexOf('.') >= 0)
                        bookFormat = fname.substring(fname.lastIndexOf('.') + 1).toLowerCase()
                }
                if (progress.currentPage !== undefined) {
                    currentPage = progress.currentPage
                    totalPages = progress.totalPages || 100
                } else if (progress.ebookProgress > 0) {
                    currentPage = Math.round(progress.ebookProgress * 100)
                    totalPages = 100
                } else {
                    var progressFraction = progress.progress || progress.currentTime || 0
                    currentPage = Math.round(progressFraction * 100)
                    totalPages = 100
                }
                isFinished = progress.isFinished || false

                var ebookFiles = media.ebookFiles || []
                if (ebookFiles.length === 0 && media.ebookFile)
                    ebookFiles = [media.ebookFile]
                tracksModel.clear()
                for (var i = 0; i < ebookFiles.length; ++i) {
                    var ef = ebookFiles[i]
                    var efMeta = ef.metadata || {}
                    tracksModel.append({
                        title: efMeta.filename || "Ebook " + (i + 1),
                        duration: 0
                    })
                }
                trackCount = ebookFiles.length
                cacheProgress = Api.itemCacheProgress(bookId)
                isCaching = cacheProgress > 0.0
                    && cacheProgress < 1.0
            } else {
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
        function onMediaCacheCoverCached(itemId) {
            if (itemId === bookId)
                coverImage.source = Api.coverUrl(bookId)
        }
        function onItemFileExported(itemId, fileIndex, destPath, ok, error) {
            if (itemId !== bookId)
                return
            var copy = {}
            var old = page.exportStates
            for (var k in old) {
                if (Number(k) !== fileIndex) copy[k] = old[k]
            }
            page.exportStates = copy
            var parts = String(destPath).replace(/^file:\/\//, "").split("/")
            var name = parts.length > 1 ? parts[parts.length - 1] : String(destPath)
            if (ok) {
                applicationWindow().showPassiveNotification(
                    qsTr("File saved: %1").arg(name), 4000)
            } else {
                applicationWindow().showPassiveNotification(
                    qsTr("Failed to save %1: %2").arg(name).arg(error), 5000)
            }
        }
        function onItemFileExportProgress(itemId, fileIndex, bytesReceived, totalBytes) {
            if (itemId !== bookId)
                return
            var old = page.exportStates
            if (!(fileIndex in old)) return
            var copy = {}
            for (var k in old) copy[k] = old[k]
            copy[fileIndex] = { bytesReceived: bytesReceived, totalBytes: totalBytes }
            page.exportStates = copy
        }
    }

    function applyServerProgress() {
        var up = Api.userProgress()
        for (var i = 0; i < up.length; ++i) {
            if (up[i].libraryItemId === bookId) {
                if (isEbook) {
                    var serverPage = up[i].currentPage || 0
                    if (serverPage === 0 && up[i].currentTime) {
                        serverPage = Math.round(up[i].currentTime * 100)
                    }
                    if (serverPage === 0 && up[i].ebookProgress) {
                        serverPage = Math.round(up[i].ebookProgress * 100)
                    }
                    if (serverPage === 0 && up[i].progress) {
                        serverPage = Math.round(up[i].progress * 100)
                    }
                    currentPage = serverPage
                    totalPages = up[i].totalPages || 100
                    isFinished = up[i].isFinished || false
                } else {
                    var serverTime = up[i].currentTime || 0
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
        Api.fetchItem(bookId)
        Api.touchCachedItem(bookId)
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

    function pushFilteredBy(field, rawValue) {
        var value = field === "series" ? U.stripSeriesNumber(rawValue) : rawValue
        var allItems = Api.currentLibraryItems()
        var matched = []
        for (var i = 0; i < allItems.length; ++i) {
            var item = allItems[i]
            var media = item.media || {}
            var metadata = media.metadata || {}
            var match = false
            if (field === "author") {
                match = U.extractAuthorName(item) === value
            } else if (field === "series") {
                var sn = U.stripSeriesNumber(metadata.seriesName || "")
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
            matched.sort(U.seriesNumberCompare)
            for (var i = 0; i < matched.length; ++i)
                numbers.push(U.extractSeriesNumber(matched[i]))
        }
        pageStack.push(Qt.resolvedUrl("FilteredBooksPage.qml"), {
            filterName: value,
            filterLibraryId: libraryId,
            books: matched,
            seriesNumbers: numbers
        })
    }
}
