import QtQuick
import QtQuick.Controls 2.15 as Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

Kirigami.AbstractCard {
    property string bookId: ""
    property string bookName: ""
    property string bookAuthor: ""
    property string bookSeries: ""
    property string bookNumber: ""
    property bool isEbook: false
    property string progressText: ""
    property real progressDuration: 0
    property real progressPages: 0
    property double cacheProgress: 0.0
    property int trackCount: 0
    property bool isCaching: false

    onBookIdChanged: {
        isCaching = false
        cacheProgress = bookId
            ? Api.itemCacheProgress(bookId) : 0.0
    }

    onCacheProgressChanged: progressRing.requestPaint()

    Connections {
        target: Api
        function onMediaCacheItemProgress(itemId, progress) {
            if (itemId === bookId) {
                cacheProgress = progress
                isCaching = progress < 1.0
            }
        }
        function onMediaCacheTrackCached(itemId) {
            if (itemId === bookId)
                cacheProgress =
                    Api.itemCacheProgress(bookId)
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
        function onMediaCacheDownloadError(itemId) {
            if (itemId === bookId) {
                isCaching = false
                cacheProgress =
                    Api.itemCacheProgress(bookId)
            }
        }
        function onMediaCacheCoverCached(itemId) {
            if (itemId === bookId)
                coverImg.source = Api.coverUrl(bookId)
        }
    }

    contentItem: RowLayout {
        spacing: Kirigami.Units.largeSpacing

        Item {
            Layout.preferredWidth:
                Kirigami.Units.iconSizes.medium
            Layout.preferredHeight:
                Kirigami.Units.iconSizes.medium
            Layout.alignment: Qt.AlignVCenter
            Image {
                id: coverImg
                anchors.fill: parent
                source: Api.coverUrl(bookId)
                fillMode: Image.PreserveAspectFit
                visible: status === Image.Ready
            }
            Kirigami.Icon {
                anchors.fill: parent
                source: isEbook
                    ? "x-office-document"
                    : "audio-x-generic"
                visible: coverImg.status !== Image.Ready
            }
        }

        Controls.Label {
            text: bookNumber || ""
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
                text: bookName || qsTr("(untitled)")
                font.weight: Font.Bold
                elide: Text.ElideRight
                Layout.fillWidth: true
            }

            Controls.Label {
                text: bookSeries || ""
                color: Kirigami.Theme.disabledTextColor
                elide: Text.ElideRight
                Layout.fillWidth: true
                visible: text.length > 0
                font.italic: true
            }

            Controls.Label {
                text: bookAuthor || qsTr("Unknown author")
                color: Kirigami.Theme.disabledTextColor
                elide: Text.ElideRight
                Layout.fillWidth: true
            }

            Controls.Label {
                text: progressText || ""
                color: Kirigami.Theme.disabledTextColor
                elide: Text.ElideRight
                Layout.fillWidth: true
                font.pointSize:
                    Kirigami.Theme.defaultFont.pointSize - 2
                visible:
                    progressDuration > 0 || progressPages > 0
            }
        }

        Item {
            Layout.preferredWidth:
                Kirigami.Units.iconSizes.small + 8
            Layout.preferredHeight:
                Kirigami.Units.iconSizes.small + 8
            Layout.alignment: Qt.AlignVCenter

            Canvas {
                id: progressRing
                anchors.fill: parent
                visible:
                    cacheProgress > 0 && cacheProgress < 1.0
                onPaint: {
                    var ctx = getContext("2d")
                    ctx.reset()
                    var cx = width / 2
                    var cy = height / 2
                    var r = Math.min(cx, cy) - 2
                    ctx.beginPath()
                    ctx.arc(cx, cy, r,
                        -Math.PI / 2,
                        -Math.PI / 2
                            + 2 * Math.PI * cacheProgress)
                    ctx.strokeStyle =
                        Kirigami.Theme.highlightColor
                    ctx.lineWidth = 2
                    ctx.stroke()
                }
            }

            Controls.ToolButton {
                anchors.centerIn: parent
                icon.name: cacheProgress >= 1.0
                    ? "dialog-ok"
                    : "document-save"
                icon.width:
                    Kirigami.Units.iconSizes.small
                icon.height:
                    Kirigami.Units.iconSizes.small
                width:
                    Kirigami.Units.iconSizes.small + 8
                height:
                    Kirigami.Units.iconSizes.small + 8
                enabled:
                    !isCaching
                    && cacheProgress < 1.0
                onClicked: {
                    if (cacheProgress >= 1.0) {
                        Api.removeCachedItem(bookId)
                        cacheProgress = 0.0
                    } else if (trackCount > 0) {
                        isCaching = true
                        Api.cacheItem(
                            bookId, trackCount)
                    }
                }
            }
        }
    }
}
