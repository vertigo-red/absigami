import QtQuick
import QtQuick.Controls 2.15 as Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

Kirigami.Page {
    id: root
    title: qsTr("SSO Login")

    property string serverUrl: ""

    ColumnLayout {
        anchors {
            top: parent.top
            left: parent.left
            right: parent.right
            margins: Kirigami.Units.gridUnit
        }
        spacing: Kirigami.Units.smallSpacing

        Kirigami.Heading {
            text: qsTr("Sign in with your OpenID provider")
            level: 2
            wrapMode: Text.Wrap
            Layout.fillWidth: true
        }

        Controls.Label {
            text: qsTr("A login page should have opened in your browser. "
                       + "If it did not, use the address below.")
            wrapMode: Text.Wrap
            Layout.fillWidth: true
        }

        Kirigami.SelectableLabel {
            id: authUrlLabel
            text: Api.oidcAuthUrl
            visible: text !== ""
            wrapMode: Text.Wrap
            Layout.fillWidth: true
            Layout.topMargin: Kirigami.Units.smallSpacing
        }

        RowLayout {
            visible: Api.oidcAuthUrl !== ""
            Layout.topMargin: Kirigami.Units.smallSpacing
            Controls.Button {
                icon.name: "edit-copy"
                text: qsTr("Copy URL")
                onClicked: {
                    Api.copyToClipboard(Api.oidcAuthUrl)
                    copyFeedback.visible = true
                    copyFeedbackTimer.restart()
                }
            }
            Controls.Button {
                icon.name: "document-open"
                text: qsTr("Open in browser")
                onClicked: Qt.openUrlExternally(Api.oidcAuthUrl)
            }
            Controls.Label {
                id: copyFeedback
                text: qsTr("Copied")
                color: Kirigami.Theme.positiveTextColor
                visible: false
            }
            Timer {
                id: copyFeedbackTimer
                interval: 1500
                onTriggered: copyFeedback.visible = false
            }
        }

        Controls.BusyIndicator {
            running: Api.oidcLoginActive
            Layout.alignment: Qt.AlignHCenter
            Layout.topMargin: Kirigami.Units.largeSpacing
        }

        Controls.Label {
            text: qsTr("Waiting for login to complete in the browser...")
            visible: Api.oidcLoginActive
            Layout.alignment: Qt.AlignHCenter
        }

        Item { Layout.fillHeight: true }
    }

    Kirigami.InlineMessage {
        id: errorBanner
        anchors {
            top: parent.top
            left: parent.left
            right: parent.right
            margins: Kirigami.Units.smallSpacing
        }
        type: Kirigami.MessageType.Error
        visible: false
        showCloseButton: true
    }

    footer: Controls.ToolBar {
        RowLayout {
            anchors.fill: parent
            Controls.ToolButton {
                icon.name: "go-previous"
                text: qsTr("Back")
                display: Controls.AbstractButton.TextBesideIcon
                onClicked: {
                    Api.cancelOidcLogin()
                    pageStack.pop()
                }
            }
            Item { Layout.fillWidth: true }
            Controls.Label {
                text: qsTr("Sign in with your OpenID provider")
                color: Kirigami.Theme.disabledTextColor
            }
            Item { Layout.fillWidth: true }
        }
    }

    Connections {
        target: Api
        function onOidcLoginFailed(msg) {
            errorBanner.text = msg
            errorBanner.visible = true
        }
        function onLoginError(msg) {
            errorBanner.text = msg
            errorBanner.visible = true
        }
    }

    Component.onCompleted: {
        if (serverUrl.length > 0)
            Api.setServerUrl(serverUrl)
        Api.startOidcLogin()
    }

    Component.onDestruction: {
        Api.cancelOidcLogin()
    }
}
