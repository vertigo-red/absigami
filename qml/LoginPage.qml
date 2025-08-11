import QtQuick
import QtQuick.Controls 2.15
import QtQuick.Layouts 1.15
import org.kde.kirigami as Kirigami
import abs 1.0

Kirigami.ScrollablePage {
    title: "Вход"

    Kirigami.FormLayout {
        id: form
        anchors.centerIn: parent
        width: Kirigami.Units.gridUnit * 20

        TextField {
            id: urlField
            Kirigami.FormData.label: "Server"
            text: Settings.serverUrl || "https://demo.audiobookshelf.com"
            onTextChanged: Settings.serverUrl = text
        }

        TextField {
            id: userField
            Kirigami.FormData.label: "Username"
            text: Settings.username || ""
            onTextChanged: Settings.username = text
        }

        TextField {
            id: passField
            Kirigami.FormData.label: "Password"
            echoMode: TextInput.Password
        }

        Button {
            id: loginBtn
            text: "Login"
            enabled: userField.text !== "" && passField.text !== ""
            onClicked: {
                Settings.token = "fake-jwt-" + userField.text
                Kirigami.ApplicationWindow.window.onLoginSuccess(Settings.token)
            }
        }

        Shortcut {
                sequence: "Return"
                onActivated: loginBtn.clicked()
            }
    }

}
