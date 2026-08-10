import QtQuick
import QtQuick.Controls 2.15 as Controls
import abs.reader
import org.kde.kirigami as Kirigami

Item {
    id: root

    property string source: ""
    property string format: ""
    property double targetFraction: 0.0
    property double fraction: doc.ready ? doc.fraction : 0.0
    property bool supportsFontSize: true

    function nextPage() {
        if (doc.ready)
            doc.next()
    }

    function prevPage() {
        if (doc.ready)
            doc.prev()
    }

    function goToFraction(f) {
        if (doc.ready)
            doc.goToFraction(f)
    }

    function fontUp() {
        doc.setFontSize(doc.fontSize + 1.0)
    }

    function fontDown() {
        doc.setFontSize(doc.fontSize - 1.0)
    }

    TextBookDocument {
        id: doc
        source: root.source
        format: root.format !== "" ? root.format
            : (root.source.length > 4
                && root.source.slice(-4).toLowerCase() === ".fb2" ? "fb2" : "epub")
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
            image: doc.image
        }

        Controls.BusyIndicator {
            anchors.centerIn: parent
            visible: !doc.ready && doc.error === ""
        }

        Controls.Label {
            anchors.centerIn: parent
            text: doc.error
            visible: doc.error !== ""
            wrapMode: Text.Wrap
            color: Kirigami.Theme.disabledTextColor
        }
    }

    onTargetFractionChanged: {
        if (doc.ready && targetFraction > 0)
            doc.goToFraction(targetFraction)
    }

    Connections {
        target: doc
        function onReadyChanged() {
            if (doc.ready && root.targetFraction > 0)
                doc.goToFraction(root.targetFraction)
        }
    }
}
