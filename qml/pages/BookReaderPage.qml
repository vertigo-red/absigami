import QtQuick
import QtQuick.Controls 2.15 as Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

Kirigami.Page {
    id: page

    property string bookId: ""
    property string bookName: ""
    property int currentPage: 0
    property int totalPages: 0

    property string bookPath: ""
    property string bookFormat: ""
    property string requestedFormat: ""
    property string textFormat: "epub"
    property bool loadingReader: true
    property string errorMessage: ""

    property QtObject activeReader: textReader
    property bool rsvpActive: activeReader
        ? (activeReader.rsvpActive || false) : false
    property double fraction: activeReader ? activeReader.fraction : 0.0
    property double targetFraction: 0.0
    property bool pendingSave: false

    // Kirigami does not recolor resource SVGs (icon.source) via icon.color,
    // so pick a pre-colored variant matching the theme instead.
    readonly property bool darkTheme:
        Kirigami.Theme.backgroundColor.hslLightness < 0.5

    title: bookName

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

    function scheduleSave() {
        if (loadingReader)
            return
        pendingSave = true
        debounceTimer.restart()
    }

    actions: [
        Kirigami.Action {
            icon.name: "document-save"
            text: qsTr("Update progress")
            onTriggered: syncProgress()
        },
        Kirigami.Action {
            icon.name: page.rsvpActive ? "x-office-document" : ""
            icon.source: page.rsvpActive
                ? ""
                : (page.darkTheme ? "qrc:/rsvp-white.svg" : "qrc:/rsvp.svg")
            text: page.rsvpActive ? qsTr("Page mode") : qsTr("RSVP")
            enabled: page.activeReader
                ? (page.activeReader.supportsRsvp || false) : false
            onTriggered: {
                if (page.activeReader)
                    page.activeReader.toggleRsvp()
            }
        },
        Kirigami.Action {
            separator: true
        },
        Kirigami.Action {
            icon.name: "dialog-ok-apply"
            text: qsTr("Mark finished")
            onTriggered: {
                if (page.activeReader)
                    page.activeReader.goToFraction(1.0)
                Api.updateProgress(page.bookId, 0, 0, 1, 100, 100)
            }
        }
    ]

    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            StackLayout {
                anchors.fill: parent
                currentIndex: activeReader === pdfReader ? 1
                    : (activeReader === comicReader ? 2 : 0)

                TextReaderPage {
                    id: textReader
                    source: page.bookFormat === "text" ? page.bookPath : ""
                    format: page.textFormat
                    targetFraction: page.targetFraction
                }

                PdfReaderPage {
                    id: pdfReader
                    source: page.bookFormat === "pdf" ? page.bookPath : ""
                    targetFraction: page.targetFraction
                }

                ComicReaderPage {
                    id: comicReader
                    source: page.bookFormat === "cbz" ? page.bookPath : ""
                    targetFraction: page.targetFraction
                }
            }

            Controls.BusyIndicator {
                anchors.centerIn: parent
                visible: page.loadingReader
            }

            Controls.Label {
                anchors.centerIn: parent
                text: page.errorMessage
                visible: page.errorMessage !== ""
                wrapMode: Text.Wrap
                color: Kirigami.Theme.disabledTextColor
            }
        }

        ReaderToolBar {
            Layout.fillWidth: true
            Layout.margins: Kirigami.Units.smallSpacing
            visible: !page.loadingReader
            fraction: page.fraction
            showTextControls: page.activeReader ? page.activeReader.supportsFontSize : false
            showRsvpControls: page.activeReader
                ? (page.activeReader.supportsRsvp || false) : false
            rsvpActive: page.rsvpActive
            rsvpPlaying: page.activeReader
                ? (page.activeReader.rsvpPlaying || false) : false
            rsvpWpm: AppSettings.readerRsvpWpm
            onPrevRequested: if (page.activeReader) page.activeReader.prevPage()
            onNextRequested: if (page.activeReader) page.activeReader.nextPage()
            onSeekRequested: (f) => { if (page.activeReader) page.activeReader.goToFraction(f) }
            onFontUpRequested: if (page.activeReader) page.activeReader.fontUp()
            onFontDownRequested: if (page.activeReader) page.activeReader.fontDown()
            onRsvpPlayRequested: if (page.activeReader) page.activeReader.rsvpTogglePlay()
            onRsvpPrevWordRequested: if (page.activeReader) page.activeReader.prevPage()
            onRsvpNextWordRequested: if (page.activeReader) page.activeReader.nextPage()
            onRsvpWpmRequested: (wpm) => {
                AppSettings.readerRsvpWpm = wpm
                if (page.activeReader) page.activeReader.setRsvpWpm(wpm)
            }
        }
    }

    Connections {
        target: page.activeReader
        function onFractionChanged() {
            page.scheduleSave()
        }
    }

    Connections {
        target: Api
        function onEbookReaderReady(itemId, path) {
            if (itemId !== page.bookId)
                return
            page.bookPath = path
            var fmt = page.requestedFormat ? String(page.requestedFormat).toLowerCase() : ""
            if (fmt === "" || fmt === "text") {
                var suffix = path.substring(path.lastIndexOf('.') + 1).toLowerCase()
                fmt = suffix === "pdf" ? "pdf"
                    : suffix === "cbz" ? "cbz"
                    : suffix === "fb2" ? "fb2" : "epub"
            }
            page.textFormat = fmt
            page.bookFormat = fmt === "pdf" ? "pdf"
                : fmt === "cbz" ? "cbz" : "text"
            page.activeReader = page.bookFormat === "pdf" ? pdfReader
                : page.bookFormat === "cbz" ? comicReader : textReader
            page.loadingReader = false
            page.scheduleSave()
        }
        function onEbookReaderError(itemId, error) {
            if (itemId !== page.bookId)
                return
            page.loadingReader = false
            page.errorMessage = error
        }
    }

    Component.onCompleted: {
        if (totalPages > 0)
            targetFraction = Math.min(1.0, Math.max(0.0, currentPage / totalPages))
        Api.prepareEbookReader(bookId, 0)
    }

    Component.onDestruction: {
        if (bookId) {
            syncProgress()
            Api.unregisterEbookForReading(bookId)
        }
    }
}
