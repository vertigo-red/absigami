import QtQuick
import QtQuick.Controls 2.15 as Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

Controls.Control {
    id: root

    property QtObject api: null

    function formatSpeed(bytesPerSec) {
        if (bytesPerSec <= 0) return "";
        if (bytesPerSec < 1024) return bytesPerSec.toFixed(0) + " B/s";
        if (bytesPerSec < 1024 * 1024) return (bytesPerSec / 1024).toFixed(1) + " KB/s";
        return (bytesPerSec / (1024 * 1024)).toFixed(1) + " MB/s";
    }

    padding: Kirigami.Units.smallSpacing
    Kirigami.Theme.colorSet: Kirigami.Theme.Header

    contentItem: ColumnLayout {
        spacing: 2

        Controls.Label {
            text: qsTr("Downloading... %1 / %2 tracks")
                .arg(api.downloadQueueCompleted)
                .arg(api.downloadQueueTotal)
            color: Kirigami.Theme.textColor
            font.pointSize: Kirigami.Theme.defaultFont.pointSize - 1
            elide: Text.ElideRight
            Layout.fillWidth: true
            Layout.leftMargin: Kirigami.Units.largeSpacing
            Layout.rightMargin: Kirigami.Units.largeSpacing
        }

        Controls.Label {
            text: root.formatSpeed(api.downloadSpeed)
            color: Kirigami.Theme.textColor
            font.pointSize: Kirigami.Theme.defaultFont.pointSize - 2
            font.italic: true
            opacity: 0.7
            elide: Text.ElideRight
            Layout.fillWidth: true
            Layout.leftMargin: Kirigami.Units.largeSpacing
            Layout.rightMargin: Kirigami.Units.largeSpacing
        }

        Controls.ProgressBar {
            from: 0.0
            to: 1.0
            value: api.downloadQueueProgress
            Layout.fillWidth: true
            Layout.leftMargin: Kirigami.Units.largeSpacing
            Layout.rightMargin: Kirigami.Units.largeSpacing
            implicitHeight: 8

            background: Rectangle {
                height: 3
                color: Kirigami.Theme.disabledTextColor
                radius: 2
                anchors.verticalCenter: parent.verticalCenter
                Rectangle {
                    width: parent.width * (parent.parent.visualPosition)
                    height: parent.height
                    color: Kirigami.Theme.highlightColor
                    radius: 2
                }
            }
        }
    }
}
