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
        for (var i = 0; i < books.length; ++i) {
            var item = books[i]
            var media = item.media || {}
            var metadata = media.metadata || {}
            var an = U.extractAuthorName(item)
            var isEbook = U.isEbook(item)
            var trkCount = isEbook ? 1
                : ((media.audioFiles || []).length || 1)
            var p = item.userMediaProgress || {}
            var pc = 0
            var pd = 0
            var progressCurrentPage = 0
            var progressTotalPages = 0
            var progressText = ""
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
                progressCurrentPage = Math.round(fraction * 100)
                progressTotalPages = 100
                progressText = Math.round(fraction * 100) + "%"
            } else {
                pc = p.currentTime || 0
                pd = p.duration || media.duration || 0
                progressText = U.formatDuration(pc) + " / " + U.formatDuration(pd)
            }
            filteredModel.append({
                id: item.id,
                name: metadata.title || item.id,
                author: an,
                number: seriesNumbers.length > i ? seriesNumbers[i] : "",
                isEbook: isEbook,
                trackCount: trkCount,
                progressCurrent: pc,
                progressDuration: pd,
                progressCurrentPage: progressCurrentPage,
                progressTotalPages: progressTotalPages,
                progressPages: progressTotalPages || 0,
                progressText: progressText
            })
        }
    }
}
