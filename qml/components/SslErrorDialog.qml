import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

Kirigami.OverlaySheet {
    id: root

    property int decisionId: -1
    property string serverHostname: ""
    property string errorMessage: ""

    title: qsTr("SSL Certificate Error")

    onVisibleChanged: {
        if (visible)
            hostLabel.text = serverHostname
    }

    ColumnLayout {
        anchors.left: parent.left
        anchors.right: parent.right
        spacing: Kirigami.Units.largeSpacing

        Controls.Label {
            text: qsTr("Server: %1").arg(root.serverHostname)
            font.weight: Font.Bold
            wrapMode: Text.WordWrap
            Layout.fillWidth: true
        }

        Controls.Label {
            text: root.errorMessage
            color: Kirigami.Theme.negativeTextColor
            wrapMode: Text.WordWrap
            Layout.fillWidth: true
        }

        Controls.Label {
            text: qsTr("The server's SSL certificate is not trusted by your system. How would you like to proceed?")
            wrapMode: Text.WordWrap
            Layout.fillWidth: true
        }

        Item { height: Kirigami.Units.smallSpacing; width: parent.width }

        Controls.Button {
            text: qsTr("Trust always")
            icon.name: "security-high"
            Layout.fillWidth: true
            onClicked: {
                Api.resolveSslDecision(root.decisionId, 2)
                root.close()
            }
        }

        Controls.Button {
            text: qsTr("Trust only this session")
            icon.name: "security-medium"
            Layout.fillWidth: true
            onClicked: {
                Api.resolveSslDecision(root.decisionId, 1)
                root.close()
            }
        }

        Controls.Button {
            text: qsTr("Do not trust")
            icon.name: "security-low"
            Layout.fillWidth: true
            onClicked: {
                Api.resolveSslDecision(root.decisionId, 0)
                root.close()
            }
        }
    }
}
