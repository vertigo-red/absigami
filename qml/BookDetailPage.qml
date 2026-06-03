import QtQuick
import QtQuick.Controls 2.15 as Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import abs 1.0

Kirigami.ScrollablePage {
    id: page
    title: bookName || "Book"

    property string bookId: ""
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

                Controls.Label {
                    text: bookAuthor
                    color: Kirigami.Theme.disabledTextColor
                    Layout.fillWidth: true
                    horizontalAlignment: Qt.AlignHCenter
                    visible: text !== ""
                }

                Controls.Label {
                    text: narratorName ? "Narrated by " + narratorName : ""
                    color: Kirigami.Theme.disabledTextColor
                    Layout.fillWidth: true
                    horizontalAlignment: Qt.AlignHCenter
                    visible: text !== ""
                }

                Controls.Label {
                    text: seriesName ? "Series: " + seriesName : ""
                    color: Kirigami.Theme.disabledTextColor
                    Layout.fillWidth: true
                    horizontalAlignment: Qt.AlignHCenter
                    visible: text !== ""
                    font.italic: true
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: Kirigami.Units.smallSpacing
                    visible: bookDuration > 0

                    Controls.ProgressBar {
                        Layout.fillWidth: true
                        from: 0; to: bookDuration
                        value: isFinished ? bookDuration : savedProgress
                        visible: savedProgress > 0 || isFinished
                    }

                    Controls.Label {
                        text: {
                            if (isFinished) return "Finished"
                            if (savedProgress > 0) return formatDuration(savedProgress) + " of " + formatDuration(bookDuration)
                            return formatDuration(bookDuration)
                        }
                        color: Kirigami.Theme.disabledTextColor
                        font.pointSize: Kirigami.Theme.defaultFont.pointSize - 2
                        Layout.alignment: Qt.AlignHCenter
                    }
                }

                Controls.Button {
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignHCenter
                    Layout.maximumWidth: Kirigami.Units.gridUnit * 15
                    text: {
                        if (isFinished) return "Replay"
                        if (savedProgress > 0) return "Resume"
                        return "Play"
                    }
                    icon.name: "media-playback-start"
                    onClicked: startPlayback()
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
                        icon.name: "media-playback-start"
                        onClicked: {
                            var win = Kirigami.ApplicationWindow.windowForObject(page)
                            win.player.setBookInfo(bookName, index, trackDurationsMs)
                            win.player.source = Api.streamUrl(bookId, index)
                            win.player.play()
                        }
                    }
                }
            }
        }
    }

    Timer {
        id: progressTimer
        interval: 30000
        repeat: true
        running: true
        onTriggered: {
            var w = Kirigami.ApplicationWindow.windowForObject(page)
            if (w && w.player.playing && w.player.duration > 0)
                Api.updateProgress(bookId, w.player.position / 1000, w.player.duration / 1000)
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

            var progress = media.progress || {}
            savedProgress = progress.currentTime || 0
            bookDuration = progress.duration || media.duration || 0
            isFinished = progress.isFinished || false

            var tracks = media.audioTracks || []
            var durs = []
            tracksModel.clear()
            for (var i = 0; i < tracks.length; ++i) {
                var track = tracks[i]
                var tMeta = track.metadata || {}
                var dur = track.duration || 0
                durs.push(dur * 1000)
                tracksModel.append({
                    title: track.title || tMeta.title || "Track " + (i + 1),
                    duration: dur
                })
            }
            trackDurationsMs = durs
        }
    }

    Component.onCompleted: {
        Api.emitCachedItem(bookId)
        Api.fetchItem(bookId)
    }

    function startPlayback() {
        var win = Kirigami.ApplicationWindow.windowForObject(page)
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

        win.player.setBookInfo(bookName, startTrack, trackDurationsMs)
        win.player.source = Api.streamUrl(bookId, startTrack)
        win.player.play()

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
            var w = Kirigami.ApplicationWindow.windowForObject(page)
            if (w && w.player.seekable) {
                w.player.seek(seekPos)
            } else {
                resumeSeekTimer.start()
            }
        }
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
