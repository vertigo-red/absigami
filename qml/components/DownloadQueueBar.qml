import QtQuick
import QtQuick.Controls 2.15 as Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

Controls.Control {
    id: root

    property QtObject api: null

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
                    width: parent.width * (parent.parent.position)
                    height: parent.height
                    color: Kirigami.Theme.highlightColor
                    radius: 2
                }
            }
        }
    }
}
