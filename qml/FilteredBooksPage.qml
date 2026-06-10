import QtQuick
import QtQuick.Controls 2.15 as Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import abs 1.0
import "BookUtils.js" as U

Kirigami.ScrollablePage {
    id: root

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
                    Controls.Label {
                        text: model.progressText || ""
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
            var an = U.extractAuthorName(item)
            var p = metadata.progress || {}
            var pc = p.currentTime || 0
            var pd = p.duration || media.duration || 0
            filteredModel.append({
                id: item.id,
                name: metadata.title || item.id,
                author: an,
                number: seriesNumbers.length > i ? seriesNumbers[i] : "",
                progressCurrent: pc,
                progressDuration: pd,
                progressText: U.formatDuration(pc) + " / " + U.formatDuration(pd)
            })
        }
    }
}
