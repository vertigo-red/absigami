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
    property string descriptionText: ""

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
                    sourceSize.width: Kirigami.Units.iconSizes.huge
                    sourceSize.height: Kirigami.Units.iconSizes.huge
                    Layout.preferredWidth: Kirigami.Units.iconSizes.huge
                    Layout.preferredHeight: Kirigami.Units.iconSizes.huge
                    Layout.alignment: Qt.AlignHCenter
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
                }

                Controls.Label {
                    id: descLabel
                    visible: text !== ""
                    wrapMode: Text.Wrap
                    Layout.fillWidth: true
                    text: descriptionText
                }
            }
        }

        Kirigami.Heading {
            level: 3
            text: "Tracks"
            visible: tracksModel.count > 0
        }

        Repeater {
            model: ListModel { id: tracksModel }

            Kirigami.BasicListItem {
                label: model.title || "Track " + (index + 1)
                subtitle: model.duration ? formatDuration(model.duration) : ""
                onClicked: {
                    var win = Kirigami.ApplicationWindow.windowForObject(page)
                    win.player.source = Api.streamUrl(bookId, index)
                    win.player.play()
                }
            }
        }
    }

    Connections {
        target: Api
        function onItemFetched(item) {
            var media = item.media || {}
            var metadata = media.metadata || {}
            descriptionText = metadata.description || ""
            var tracks = media.audioTracks || []
            tracksModel.clear()
            for (var i = 0; i < tracks.length; ++i) {
                var track = tracks[i]
                var tMeta = track.metadata || {}
                tracksModel.append({
                    title: track.title || tMeta.title || "Track " + (i + 1),
                    duration: track.duration || 0
                })
            }
        }
    }

    Component.onCompleted: {
        Api.fetchItem(bookId)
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
