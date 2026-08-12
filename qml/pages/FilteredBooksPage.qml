import QtQuick
import QtQuick.Controls 2.15 as Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "../components"
import "../js/BookUtils.js" as U

Kirigami.ScrollablePage {
    id: root

    property string filterName: ""
    property string filterLibraryId: ""
    property var books: []
    property var seriesNumbers: []

    title: filterName

    header: RowLayout {
        Layout.fillWidth: true
        Layout.leftMargin: Kirigami.Units.largeSpacing
        Layout.rightMargin: Kirigami.Units.largeSpacing
        Layout.topMargin: Kirigami.Units.smallSpacing
        Layout.bottomMargin: Kirigami.Units.smallSpacing
        spacing: Kirigami.Units.smallSpacing

        Item {
            Layout.fillWidth: true
            implicitHeight: allButton.implicitHeight

            Controls.Button {
                id: allButton
                anchors.fill: parent
                text: qsTr("Cache all")
                icon.name: "document-save"
                enabled: filteredModel.count > 0
                onClicked: cacheBooks(false)
            }
        }

        Item {
            Layout.fillWidth: true
            implicitHeight: allButton.implicitHeight

            Controls.Button {
                id: unfinishedButton
                anchors.fill: parent
                text: qsTr("Cache unfinished")
                icon.name: "document-save"
                enabled: filteredModel.count > 0
                onClicked: cacheBooks(true)
            }
        }
    }

    Kirigami.CardsListView {
        model: ListModel { id: filteredModel }

        delegate: BookCard {
            bookId: model.id
            bookName: model.name
            bookAuthor: model.author
            bookNumber: model.number || ""
            isEbook: model.isEbook
            trackCount: model.trackCount || 0
            progressText: model.progressText || ""
            progressDuration: model.progressDuration || 0
            progressPages: model.progressPages || 0
            onClicked: pageStack.push(Qt.resolvedUrl("BookDetailPage.qml"), {
                bookId: model.id, libraryId: root.filterLibraryId,
                bookName: model.name, bookAuthor: model.author
            })
        }

        Kirigami.PlaceholderMessage {
            anchors.centerIn: parent
            visible: filteredModel.count === 0
            text: qsTr("No books")
        }
    }

    Component.onCompleted: {
        var progressMap = {}
        var up = Api.userProgress()
        for (var j = 0; j < up.length; ++j)
            progressMap[up[j].libraryItemId] = up[j]

        for (var i = 0; i < books.length; ++i) {
            var item = books[i]
            var media = item.media || {}
            var metadata = media.metadata || {}
            var an = U.extractAuthorName(item)
            var isEbook = U.isEbook(item)
            var trkCount = isEbook ? 1
                : ((media.audioFiles || []).length || 1)
            var pi = U.progressInfo(item, progressMap)
            filteredModel.append({
                id: item.id,
                name: metadata.title || item.id,
                author: an,
                number: seriesNumbers.length > i ? seriesNumbers[i] : "",
                isEbook: isEbook,
                trackCount: trkCount,
                progressDuration: pi.progressDuration,
                progressPages: pi.progressPages,
                progressText: pi.progressText
            })
        }
    }

    function cacheBooks(unfinishedOnly) {
        var progressMap = {}
        if (unfinishedOnly) {
            var up = Api.userProgress()
            for (var i = 0; i < up.length; ++i)
                progressMap[up[i].libraryItemId] = up[i]
        }
        for (var i = 0; i < root.books.length; ++i) {
            var item = root.books[i]
            if (unfinishedOnly && U.isFinished(item, progressMap))
                continue
            var tc = U.itemTrackCount(item)
            if (tc > 0 && Api.itemCacheProgress(item.id) < 1.0)
                Api.cacheItem(item.id, tc)
        }
    }
}
