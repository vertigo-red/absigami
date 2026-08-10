import QtQuick
import QtQuick.Controls 2.15 as Controls
import abs.reader
import org.kde.kirigami as Kirigami

Item {
    id: root

    property string source: ""
    property double targetFraction: 0.0
    property double fraction: pdf.pageCount > 0 ? pdf.fraction : 0.0
    property bool supportsFontSize: false

    function nextPage() {
        if (pdf.pageCount > 0)
            pdf.next()
    }

    function prevPage() {
        if (pdf.pageCount > 0)
            pdf.prev()
    }

    function goToFraction(f) {
        if (pdf.pageCount > 0)
            pdf.goToFraction(f)
    }

    PdfBookDocument {
        id: pdf
        source: root.source
        viewportWidth: viewport.width
        viewportHeight: viewport.height
        pageTheme: AppSettings.readerPageTheme
    }

    Item {
        id: viewport
        anchors.fill: parent
        clip: true

        BookPageItem {
            anchors.fill: parent
            image: pdf.image
        }

        Controls.BusyIndicator {
            anchors.centerIn: parent
            visible: pdf.pageCount === 0 && pdf.error === ""
        }

        Controls.Label {
            anchors.centerIn: parent
            text: pdf.error
            visible: pdf.error !== ""
            wrapMode: Text.Wrap
            color: Kirigami.Theme.disabledTextColor
        }
    }

    onTargetFractionChanged: {
        if (pdf.pageCount > 0 && targetFraction > 0)
            pdf.goToFraction(targetFraction)
    }

    Connections {
        target: pdf
        function onLoaded() {
            if (root.targetFraction > 0)
                pdf.goToFraction(root.targetFraction)
        }
    }
}
