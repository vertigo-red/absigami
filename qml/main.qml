import QtQuick
import QtMultimedia
import org.kde.kirigami as Kirigami
import abs 1.0

Kirigami.ApplicationWindow {
    id: root
    title: "Absigami"
    width: 480; height: 720; minimumWidth: 360; minimumHeight: 480
    visible: true

    readonly property QtObject player: playerItem

    pageStack.initialPage: Qt.resolvedUrl("LoginPage.qml")

    Component.onCompleted: {
        Api.restoreCredentials()
        if (Api.loggedIn)
            Api.authorize()
    }

    footer: Api.loggedIn && root.player.source !== "" ? playerBar : null

    readonly property QtObject playerBar: PlayerBar {
        player: root.player
    }

    Connections {
        target: Api
        function onLoginSuccess(token) {
            Api.persistCredentials()
            pageStack.clear()
            pageStack.push(Qt.resolvedUrl("HomePage.qml"))
        }
        function onAuthorizeSuccess() {
            pageStack.clear()
            pageStack.push(Qt.resolvedUrl("HomePage.qml"))
        }
        function onAuthorizeError(msg) {
            Api.clearPersistedCredentials()
            Api.logout()
        }
    }

    AudioEngine {
        id: playerItem
    }

    function navigateTo(page, props) {
        pageStack.push(Qt.resolvedUrl(page), props)
    }

    function logout() {
        Api.clearPersistedCredentials()
        Api.logout()
        pageStack.clear()
        pageStack.push(Qt.resolvedUrl("LoginPage.qml"))
    }
}
