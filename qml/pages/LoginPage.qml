import QtQuick
import QtQuick.Controls 2.15 as Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

Kirigami.ScrollablePage {
    title: qsTr("Login")

    property string errorMessage: ""
    property bool checkingServer: false
    property bool serverVerified: false
    property bool loggingIn: false
    property bool autoLoggingIn: false
    property bool isLoginPage: true

    function startServerCheck() {
        if (urlField.text.trim() === "")
            return
        errorLabel.text = ""
        serverVerified = false
        checkingServer = true
        spinner.running = true
        Api.setServerUrl(urlField.text)
        Api.pingServer()
    }

    Timer {
        id: debounceTimer
        interval: 600
        onTriggered: startServerCheck()
    }

    property bool oidcEnabled: false
    property bool localEnabled: true
    property bool infoVisible: false

    ColumnLayout {
        anchors.centerIn: parent
        width: Math.min(parent.width - Kirigami.Units.gridUnit * 4,
                        Kirigami.Units.gridUnit * 22)
        spacing: Kirigami.Units.smallSpacing

        Kirigami.Heading {
            text: qsTr("Absigami")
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
            placeholderText: qsTr("https://server.audiobookshelf.com")
            text: AppSettings.serverUrl || "https://demo.audiobookshelf.com"
            Layout.fillWidth: true
            enabled: !loggingIn
            onTextChanged: {
                AppSettings.serverUrl = text
                serverVerified = false
                debounceTimer.restart()
            }

            rightActions: Kirigami.Action {
                icon.name: "edit-clear"
                visible: urlField.text.length > 0
                onTriggered: {
                    urlField.clear()
                    debounceTimer.stop()
                    checkingServer = false
                    serverVerified = false
                    spinner.running = false
                }
            }
        }

        Kirigami.ActionTextField {
            id: userField
            placeholderText: qsTr("Username")
            text: AppSettings.username || ""
            Layout.fillWidth: true
            enabled: serverVerified && !loggingIn && localEnabled
            visible: localEnabled
            onTextChanged: AppSettings.username = text

            rightActions: Kirigami.Action {
                icon.name: "edit-clear"
                visible: userField.text.length > 0
                onTriggered: userField.clear()
            }
        }

        Kirigami.PasswordField {
            id: passField
            placeholderText: qsTr("Password")
            Layout.fillWidth: true
            enabled: serverVerified && !loggingIn && localEnabled
            visible: localEnabled
            onAccepted: {
                if (loginBtn.enabled)
                    loginBtn.clicked()
            }
        }

        Item { height: Kirigami.Units.smallSpacing; width: 1; visible: localEnabled }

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
            text: checkingServer ? qsTr("Connecting...")
                  : loggingIn ? qsTr("Logging in...")
                  : qsTr("Login")
            enabled: {
                if (checkingServer || loggingIn) return false
                return serverVerified && userField.text !== ""
                       && passField.text !== ""
            }
            Layout.fillWidth: true
            visible: localEnabled
            onClicked: {
                errorLabel.text = ""
                loggingIn = true
                spinner.running = true
                Api.login(urlField.text, userField.text, passField.text)
            }
        }

        Kirigami.Separator {
            Layout.fillWidth: true
            visible: oidcEnabled && serverVerified
            Layout.topMargin: Kirigami.Units.smallSpacing
            Layout.bottomMargin: Kirigami.Units.smallSpacing
        }

        RowLayout {
            visible: oidcEnabled && serverVerified
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing

            Controls.Button {
                text: qsTr("Login with SSO")
                icon.name: "network-connect"
                Layout.fillWidth: true
                enabled: !loggingIn
                onClicked: {
                    errorLabel.text = ""
                    pageStack.push(Qt.resolvedUrl("OidcAuthPage.qml"), {
                        serverUrl: AppSettings.serverUrl
                    })
                }
            }

            Controls.ToolButton {
                icon.name: "dialog-information"
                text: qsTr("SSO setup information")
                display: Controls.AbstractButton.IconOnly
                enabled: !loggingIn
                onClicked: infoVisible = !infoVisible
            }
        }

        Controls.Label {
            text: qsTr("SSO login requires the server to allow "
                       + "authentication from this app. Add "
                       + "absigami://oauth to the allowed mobile redirect "
                       + "URIs in the Audiobookshelf server settings.")
            visible: infoVisible && oidcEnabled && serverVerified
            wrapMode: Text.Wrap
            Layout.fillWidth: true
        }

        Kirigami.Separator {
            Layout.fillWidth: true
            visible: Api.offlineAvailable
            Layout.topMargin: Kirigami.Units.smallSpacing
            Layout.bottomMargin: Kirigami.Units.smallSpacing
        }

        Controls.Button {
            text: qsTr("Offline mode")
            icon.name: "network-offline"
            visible: Api.offlineAvailable
            Layout.fillWidth: true
            onClicked: {
                errorLabel.text = ""
                Api.enterOfflineMode()
                pageStack.push(Qt.resolvedUrl("HomePage.qml"))
            }
        }
    }

    Connections {
        target: Api
        function onPingSuccess() {
            Api.fetchServerStatus(urlField.text)
        }
        function onPingError(msg) {
            checkingServer = false
            spinner.running = false
            errorLabel.text = qsTr("Server ping failed: %1").arg(msg)
        }
        function onServerStatusFetched(statusData) {
            checkingServer = false
            spinner.running = false
            if (!statusData.isInit) {
                errorLabel.text = qsTr("Server is not initialized")
                return
            }
            serverVerified = true
            errorLabel.text = ""
            if (statusData.authMethods) {
                oidcEnabled = statusData.authMethods.indexOf("openid") >= 0
                localEnabled = statusData.authMethods.indexOf("local") >= 0
            }
        }
        function onServerStatusError(msg) {
            checkingServer = false
            spinner.running = false
            errorLabel.text = qsTr("Server check failed: %1").arg(msg)
        }
        function onCredentialsRestored() {
            spinner.running = true
            autoLoggingIn = true
        }
        function onAuthorizeSuccess() {
            spinner.running = false
            autoLoggingIn = false
        }
        function onAuthorizeError(msg) {
            spinner.running = false
            if (autoLoggingIn) {
                autoLoggingIn = false
                return
            }
            errorLabel.text = msg
        }
        function onLoginError(msg) {
            loggingIn = false
            spinner.running = false
            autoLoggingIn = false
            errorLabel.text = msg
        }
        function onLoginSuccess(token) {
            loggingIn = false
            spinner.running = false
            autoLoggingIn = false
        }
    }
}
