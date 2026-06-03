import QtQuick
import QtQuick.Controls 2.15 as Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import abs 1.0

Kirigami.ScrollablePage {
    id: page
    title: libraryName || "Library"

    property string libraryId: ""
    property string libraryName: ""

    leftPadding: 0; rightPadding: 0
    topPadding: 0; bottomPadding: 0

    Controls.BusyIndicator {
        anchors.centerIn: parent
        running: bookModel.count === 0
    }

    Kirigami.CardsListView {
        id: bookList
        model: ListModel { id: bookModel }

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

        Kirigami.PlaceholderMessage {
            anchors.centerIn: parent
            visible: bookModel.count === 0
            text: "No books in this library"
        }
    }

    Component.onCompleted: {
        Api.fetchLibraryItems(libraryId)
    }

    Connections {
        target: Api
        function onLibraryItemsFetched(items) {
            bookModel.clear()
            for (var i = 0; i < items.length; ++i) {
                var item = items[i]
                var media = item.media || {}
                var metadata = media.metadata || {}
                bookModel.append({
                    id: item.id,
                    name: metadata.title || item.id,
                    author: metadata.authorName || "",
                })
            }
        }
    }
}
