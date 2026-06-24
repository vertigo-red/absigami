import QtQuick
import QtQuick.Controls 2.15 as Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import abs 1.0

Kirigami.AbstractCard {
    property string bookId: ""
    property string bookName: ""
    property string bookAuthor: ""
    property string bookSeries: ""
    property string bookNumber: ""
    property bool isEbook: false
    property string progressText: ""
    property real progressDuration: 0
    property real progressPages: 0

    contentItem: RowLayout {
        spacing: Kirigami.Units.largeSpacing

        Item {
            Layout.preferredWidth: Kirigami.Units.iconSizes.medium
            Layout.preferredHeight: Kirigami.Units.iconSizes.medium
            Layout.alignment: Qt.AlignVCenter
            Image {
                id: coverImg
                anchors.fill: parent
                source: Api.coverUrl(bookId)
                fillMode: Image.PreserveAspectFit
                visible: status === Image.Ready
            }
            Kirigami.Icon {
                anchors.fill: parent
                source: isEbook ? "x-office-document" : "audio-x-generic"
                visible: coverImg.status !== Image.Ready
            }
        }

        Controls.Label {
            text: bookNumber || ""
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
                text: bookName || qsTr("(untitled)")
                font.weight: Font.Bold
                elide: Text.ElideRight
                Layout.fillWidth: true
            }

            Controls.Label {
                text: bookSeries || ""
                color: Kirigami.Theme.disabledTextColor
                elide: Text.ElideRight
                Layout.fillWidth: true
                visible: text.length > 0
                font.italic: true
            }

            Controls.Label {
                text: bookAuthor || qsTr("Unknown author")
                color: Kirigami.Theme.disabledTextColor
                elide: Text.ElideRight
                Layout.fillWidth: true
            }

            Controls.Label {
                text: progressText || ""
                color: Kirigami.Theme.disabledTextColor
                elide: Text.ElideRight
                Layout.fillWidth: true
                font.pointSize: Kirigami.Theme.defaultFont.pointSize - 2
                visible: progressDuration > 0 || progressPages > 0
            }
        }
    }
}
