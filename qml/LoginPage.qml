import QtQuick
import QtQuick.Controls 2.15 as Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import abs 1.0

Kirigami.ScrollablePage {
    title: "Login"

    property string errorMessage: ""

    ColumnLayout {
        anchors.centerIn: parent
        width: Math.min(parent.width - Kirigami.Units.gridUnit * 4,
                        Kirigami.Units.gridUnit * 22)
        spacing: Kirigami.Units.smallSpacing

        Kirigami.Heading {
            text: "Absigami"
            level: 1
            Layout.alignment: Qt.AlignHCenter
        }

        Kirigami.Separator {
            Layout.fillWidth: true
            Layout.topMargin: Kirigami.Units.smallSpacing
            Layout.bottomMargin: Kirigami.Units.largeSpacing
        }

        Kirigami.ActionTextField {
            id: urlField
            placeholderText: "https://server.audiobookshelf.com"
            text: Settings.serverUrl || "https://demo.audiobookshelf.com"
            Layout.fillWidth: true
            onTextChanged: Settings.serverUrl = text

            rightActions: Kirigami.Action {
                icon.name: "edit-clear"
                visible: urlField.text.length > 0
                onTriggered: urlField.clear()
            }
        }

        Kirigami.ActionTextField {
            id: userField
            placeholderText: "Username"
            text: Settings.username || ""
            Layout.fillWidth: true
            onTextChanged: Settings.username = text

            rightActions: Kirigami.Action {
                icon.name: "edit-clear"
                visible: userField.text.length > 0
                onTriggered: userField.clear()
            }
        }

        Kirigami.PasswordField {
            id: passField
            placeholderText: "Password"
            Layout.fillWidth: true
            onAccepted: loginBtn.clicked()
        }

        Item { height: Kirigami.Units.smallSpacing; width: 1 }

        Controls.BusyIndicator {
            id: spinner
            running: false
            Layout.alignment: Qt.AlignHCenter
        }

        Kirigami.SelectableLabel {
            id: errorLabel
            color: Kirigami.Theme.negativeTextColor
            text: errorMessage
            visible: text !== ""
            wrapMode: Text.Wrap
            Layout.fillWidth: true
        }

        Controls.Button {
            id: loginBtn
            text: "Login"
            enabled: userField.text !== "" && passField.text !== ""
            Layout.fillWidth: true
            onClicked: {
                errorLabel.text = ""
                spinner.running = true
                Api.login(urlField.text, userField.text, passField.text)
            }
        }
    }

    Connections {
        target: Api
        function onCredentialsRestored() {
            spinner.running = true
        }
        function onAuthorizeSuccess() {
            spinner.running = false
        }
        function onAuthorizeError(msg) {
            spinner.running = false
            errorLabel.text = msg
        }
        function onLoginError(msg) {
            spinner.running = false
            errorLabel.text = msg
        }
    }
}
