import QtQuick
import QtQuick.Controls 2.15 as Controls
import abs.reader
import org.kde.kirigami as Kirigami

Item {
    id: root

    property string source: ""
    property double targetFraction: 0.0
    property double fraction: comic.count > 0 ? comic.fraction : 0.0
    property bool supportsFontSize: false

    function nextPage() {
        if (comic.count > 0)
            comic.next()
    }

    function prevPage() {
        if (comic.count > 0)
            comic.prev()
    }

    function goToFraction(f) {
        if (comic.count > 0)
            comic.goToFraction(f)
    }

    CbzReader {
        id: comic
        source: root.source
        pageTheme: AppSettings.readerPageTheme
    }

    Item {
        anchors.fill: parent
        clip: true

        BookPageItem {
            anchors.fill: parent
            image: comic.image
        }

        Controls.BusyIndicator {
            anchors.centerIn: parent
            visible: comic.loading && comic.count === 0
        }

        Controls.Label {
            anchors.centerIn: parent
            text: qsTr("No images found in archive")
            visible: !comic.loading && comic.count === 0
            wrapMode: Text.Wrap
            color: Kirigami.Theme.disabledTextColor
        }
    }

    onTargetFractionChanged: {
        if (comic.count > 0 && targetFraction > 0)
            comic.goToFraction(targetFraction)
    }

    Connections {
        target: comic
        function onLoaded() {
            if (root.targetFraction > 0)
                comic.goToFraction(root.targetFraction)
        }
    }
}
