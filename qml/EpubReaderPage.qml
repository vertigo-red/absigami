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
    property double fraction: 0.0
    property double targetFraction: 0.0
    property string currentCfi: ""
    property string bookUrl: ""
    property bool loadingReader: true
    property bool pendingSave: false

    title: bookName

    property bool readerDark: Kirigami.Theme.colorScheme === Kirigami.Theme.Dark

    function applyColorScheme() {
        var bg = Kirigami.Theme.backgroundColor
        webView.runJavaScript("window.setColorScheme('" + (readerDark ? 'dark' : 'light') + "','" + bg + "')")
    }

    onReaderDarkChanged: {
        if (!loadingReader)
            applyColorScheme()
    }

    function syncProgress() {
        if (!bookId || fraction <= 0)
            return
        Api.updateProgress(bookId, 0, 0, -1, Math.round(fraction * 100), 100)
    }

    Timer {
        id: debounceTimer
        interval: 2000
        repeat: false
        onTriggered: {
            if (pendingSave) {
                pendingSave = false
                syncProgress()
            }
        }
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

        Controls.BusyIndicator {
            Layout.alignment: Qt.AlignCenter
            visible: loadingReader
        }

        WebEngineView {
            id: webView
            Layout.fillWidth: true
            Layout.fillHeight: true
            focus: true
            visible: !loadingReader

            webChannel: readerChannel

            onLoadingChanged: {
                if (!loading && bookUrl) {
                    var urlStr = webView.url.toString()
                    if (urlStr.indexOf("index.html") >= 0) {
                        webView.runJavaScript("window.openBook('" + bookUrl + "')")
                    }
                }
            }

            onJavaScriptConsoleMessage: {
                var msg = "JS: [" + sourceID + ":" + lineNumber + "] " + message
                if (level === WebEngineView.WarningMessageLevel)
                    console.warn(msg)
                else if (level === WebEngineView.ErrorMessageLevel)
                    console.error(msg)
                else
                    console.log(msg)
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.margins: Kirigami.Units.smallSpacing
            spacing: Kirigami.Units.smallSpacing
            visible: !loadingReader

            Controls.Button {
                text: qsTr("<")
                onClicked: {
                    webView.runJavaScript("window.prev()")
                }
            }

            Controls.Slider {
                id: progressSlider
                Layout.fillWidth: true
                from: 0.0
                to: 1.0
                value: fraction
                onMoved: {
                    webView.runJavaScript("window.goToFraction(" + value + ")")
                }
            }

            Controls.Button {
                text: qsTr(">")
                onClicked: {
                    webView.runJavaScript("window.next()")
                }
            }

            Controls.Label {
                text: Math.round(fraction * 100) + "%"
                color: Kirigami.Theme.disabledTextColor
                font.pointSize: Kirigami.Theme.defaultFont.pointSize - 1
            }

            Item { Layout.fillWidth: true }

            Controls.Button {
                text: qsTr("Mark finished")
                onClicked: {
                    fraction = 1.0
                    Api.updateProgress(bookId, 0, 0, 1, 100, 100)
                }
            }
        }
    }

    Connections {
        target: Api
        function onEbookReaderReady(itemId, url) {
            if (itemId === bookId) {
                bookUrl = url
                loadingReader = false
                var urlStr = webView.url.toString()
                if (urlStr.indexOf("index.html") >= 0 && !webView.loading)
                    webView.runJavaScript("window.openBook('" + bookUrl + "')")
            }
        }
        function onEbookReaderError(itemId, error) {
            if (itemId === bookId) {
                console.error("Ebook reader error:", error)
                loadingReader = false
            }
        }
    }

    Connections {
        target: readerBridge
        function onMessageReceived(json) {
            var msg = JSON.parse(json)
            if (msg.type === "book-ready") {
                applyColorScheme()
                if (targetFraction > 0) {
                    webView.runJavaScript("window.goToFraction(" + targetFraction + ")")
                }
            } else if (msg.type === "relocate") {
                fraction = msg.fraction || 0
                currentCfi = msg.cfi || ""
                if (msg.currentPage > 0) {
                    currentPage = msg.currentPage
                    totalPages = msg.totalPages || 0
                }
                pendingSave = true
                debounceTimer.restart()
            }
        }
    }

    Component.onCompleted: {
        if (totalPages > 0) {
            fraction = Math.min(1.0, Math.max(0.0, currentPage / totalPages))
            targetFraction = fraction
        }
        webView.url = "qrc:/abs/index.html"
        Api.prepareEbookReader(bookId, 0)
    }

    Component.onDestruction: {
        if (bookId) {
            syncProgress()
            Api.unregisterEbookForReading(bookId)
        }
    }
}
