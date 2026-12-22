import QtQuick
import QtQuick.Controls 2.15 as Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

Kirigami.ScrollablePage {
    id: page
    title: qsTr("Login")

    property string errorMessage: ""
    property bool checkingServer: false
    property bool serverVerified: false
    property bool loggingIn: false
    property bool autoLoggingIn: false
    property bool isLoginPage: true

    // Set once the page finished its initial binding pass and can
    // react to user edits instead of programmatic text updates.
    property bool uiReady: false
    property bool suppressUrlCheck: false

    readonly property bool startupBusy:
        Api.restoringCredentials || autoLoggingIn
    readonly property bool busy:
        startupBusy || loggingIn || checkingServer
    readonly property string serverHost: {
        var url = urlField.text.trim()
        return url.replace(/^https?:\/\//, "").replace(/\/.*$/, "")
    }
    readonly property string busyText: {
        if (Api.restoringCredentials)
            return qsTr("Restoring saved session...")
        if (autoLoggingIn)
            return serverHost !== ""
                ? qsTr("Connecting to %1...").arg(serverHost)
                : qsTr("Connecting...")
        if (loggingIn)
            return qsTr("Signing in...")
        if (checkingServer)
            return qsTr("Checking server...")
        return ""
    }

    function startServerCheck() {
        if (urlField.text.trim() === "")
            return
        if (startupBusy)
            return
        debounceTimer.stop()
        serverVerified = false
        checkingServer = true
        Api.setServerUrl(urlField.text)
        Api.pingServer()
    }

    // Called by App.qml when restoring the saved session fails.
    function finishAutoLogin(msg) {
        if (!autoLoggingIn && errorMessage === msg)
            return
        debounceTimer.stop()
        autoLoggingIn = false
        checkingServer = false
        errorMessage = msg
        // The saved session implies the server was reachable
        // earlier, so let the user edit credentials right away.
        serverVerified = true
        // Refresh auth methods (local/SSO) in the background.
        Api.fetchServerStatus(urlField.text)
        passField.forceActiveFocus()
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

        RowLayout {
            Layout.alignment: Qt.AlignHCenter
            Layout.topMargin: Kirigami.Units.smallSpacing
            spacing: Kirigami.Units.smallSpacing
            visible: page.busy

            Controls.BusyIndicator {
                running: page.busy
                visible: page.busy
            }

            Controls.Label {
                text: page.busyText
                visible: text !== ""
            }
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
            enabled: !loggingIn && !page.startupBusy
            onTextChanged: {
                if (!page.uiReady || page.suppressUrlCheck)
                    return
                AppSettings.serverUrl = text
                serverVerified = false
                errorMessage = ""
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
            onTextChanged: {
                AppSettings.username = text
                if (page.uiReady)
                    errorMessage = ""
            }

            rightActions: Kirigami.Action {
                icon.name: "edit-clear"
                visible: userField.text.length > 0
                onTriggered: userField.clear()
            }
        }

        Kirigami.PasswordField {
            id: passField
            placeholderText: page.startupBusy
                ? qsTr("Not required — restoring session")
                : qsTr("Password")
            Layout.fillWidth: true
            enabled: serverVerified && !loggingIn && localEnabled
            visible: localEnabled
            onTextChanged: {
                if (page.uiReady)
                    errorMessage = ""
            }
            onAccepted: {
                if (loginBtn.enabled)
                    loginBtn.clicked()
            }
        }

        Item { height: Kirigami.Units.smallSpacing; width: 1; visible: localEnabled }

        Kirigami.SelectableLabel {
            color: Kirigami.Theme.negativeTextColor
            text: errorMessage
            visible: text !== ""
            wrapMode: Text.Wrap
            Layout.fillWidth: true
        }

        Controls.Button {
            id: loginBtn
            text: page.autoLoggingIn ? qsTr("Restoring session...")
                  : checkingServer ? qsTr("Connecting...")
                  : loggingIn ? qsTr("Logging in...")
                  : qsTr("Login")
            enabled: {
                if (page.busy) return false
                return serverVerified && userField.text !== ""
                       && passField.text !== ""
            }
            Layout.fillWidth: true
            visible: localEnabled
            onClicked: {
                errorMessage = ""
                loggingIn = true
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
                enabled: !page.busy
                onClicked: {
                    errorMessage = ""
                    pageStack.push(Qt.resolvedUrl("OidcAuthPage.qml"), {
                        serverUrl: AppSettings.serverUrl
                    })
                }
            }

            Controls.ToolButton {
                icon.name: "dialog-information"
                text: qsTr("SSO setup information")
                display: Controls.AbstractButton.IconOnly
                enabled: !page.busy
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
                errorMessage = ""
                Api.enterOfflineMode()
                pageStack.push(Qt.resolvedUrl("HomePage.qml"))
            }
        }
    }

    Component.onCompleted: {
        uiReady = true
        if (Qt.platform.os === "android")
            console.info("Absigami login ready")
        if (!Api.restoringCredentials)
            startServerCheck()
    }

    Connections {
        target: Api
        function onRestoringCredentialsChanged() {
            if (!Api.restoringCredentials && !autoLoggingIn)
                startServerCheck()
        }
        function onPingSuccess() {
            Api.fetchServerStatus(urlField.text)
        }
        function onPingError(msg) {
            checkingServer = false
            if (errorMessage === "")
                errorMessage = qsTr("Server ping failed: %1").arg(msg)
        }
        function onServerStatusFetched(statusData) {
            checkingServer = false
            if (!statusData.isInit) {
                errorMessage = qsTr("Server is not initialized")
                return
            }
            serverVerified = true
            if (statusData.authMethods) {
                oidcEnabled = statusData.authMethods.indexOf("openid") >= 0
                localEnabled = statusData.authMethods.indexOf("local") >= 0
            }
        }
        function onServerStatusError(msg) {
            checkingServer = false
            if (errorMessage === "")
                errorMessage = qsTr("Server check failed: %1").arg(msg)
        }
        function onCredentialsRestored() {
            debounceTimer.stop()
            suppressUrlCheck = true
            if (Api.serverUrl !== "")
                urlField.text = Api.serverUrl
            if (Api.username !== "")
                userField.text = Api.username
            suppressUrlCheck = false
            autoLoggingIn = true
        }
        function onAuthorizeSuccess() {
            autoLoggingIn = false
        }
        function onAuthorizeError(msg) {
            if (autoLoggingIn)
                finishAutoLogin(msg)
        }
        function onLoginError(msg) {
            loggingIn = false
            errorMessage = msg
        }
        function onLoginSuccess(token) {
            loggingIn = false
        }
    }
}
