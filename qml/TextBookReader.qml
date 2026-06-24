import QtQuick
import QtQuick.Controls 2.15 as Controls
import QtQuick.Layouts
import QtWebEngine
import org.kde.kirigami as Kirigami
import abs 1.0

Kirigami.Page {
    id: root

    property string bookId: ""
    property string bookName: ""
    property int currentPage: 0
    property int totalPages: 0
    property var ebookFileUrls: []

    title: bookName

    function resolvedFileUrl(index) {
        if (bookId) {
            var local = Api.localEbookFileUrl(bookId, index)
            if (local)
                return local
        }
        if (index >= 0 && index < ebookFileUrls.length)
            return ebookFileUrls[index]
        return ""
    }

    function openFile(index) {
        var url = resolvedFileUrl(index)
        if (url)
            webView.url = url
    }

    function syncProgress() {
        if (bookId && currentPage > 0)
            Api.updateProgress(bookId, 0, 0, -1, currentPage, totalPages)
    }

    actions: [
        Kirigami.Action {
            icon.name: "document-save"
            text: qsTr("Update progress")
            onTriggered: syncProgress()
        }
    ]

    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        Controls.TabBar {
            id: fileTabs
            Layout.fillWidth: true
            visible: ebookFileUrls.length > 1

            Repeater {
                model: ebookFileUrls
                Controls.TabButton {
                    text: qsTr("File %1").arg(index + 1)
                    width: implicitWidth
                }
            }

            onCurrentIndexChanged: openFile(currentIndex)
        }

        WebEngineView {
            id: webView
            Layout.fillWidth: true
            Layout.fillHeight: true
            focus: true

            onLoadingChanged: {
                if (!loading)
                    root.syncProgress()
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.margins: Kirigami.Units.smallSpacing
            spacing: Kirigami.Units.smallSpacing
            visible: totalPages > 0

            Controls.Button {
                text: qsTr("<")
                onClicked: {
                    if (currentPage > 1) {
                        currentPage--
                        syncProgress()
                    }
                }
            }

            Controls.TextField {
                id: pageInput
                text: String(currentPage)
                inputMethodHints: Qt.ImhDigitsOnly
                horizontalAlignment: Text.AlignHCenter
                Layout.preferredWidth: Kirigami.Units.gridUnit * 4

                onEditingFinished: {
                    var p = parseInt(text, 10)
                    if (!isNaN(p) && p > 0 && p <= totalPages) {
                        currentPage = p
                        syncProgress()
                    }
                }
            }

            Controls.Label {
                text: "/ " + totalPages
                color: Kirigami.Theme.disabledTextColor
            }

            Controls.Button {
                text: qsTr(">")
                onClicked: {
                    if (currentPage < totalPages) {
                        currentPage++
                        syncProgress()
                    }
                }
            }

            Item { Layout.fillWidth: true }

            Controls.Button {
                text: qsTr("Mark finished")
                onClicked: {
                    currentPage = totalPages
                    Api.updateProgress(bookId, 0, 0, 1, currentPage, totalPages)
                }
            }
        }
    }

    Component.onCompleted: {
        if (ebookFileUrls.length > 0)
            webView.url = ebookFileUrls[0]
    }
}
