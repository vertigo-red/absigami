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

    pageStack.initialPage: Settings.loggedIn
        ? Qt.resolvedUrl("HomePage.qml")
        : Qt.resolvedUrl("LoginPage.qml")

    footer: Settings.loggedIn && root.player.source !== "" ? playerBar : null

    readonly property QtObject playerBar: PlayerBar {
        player: root.player
    }

    Connections {
        target: Api
        function onLoginSuccess(token) {
            Settings.token = token
            Settings.serverUrl = Api.serverUrl
            pageStack.clear()
            pageStack.push(Qt.resolvedUrl("HomePage.qml"))
        }
    }

    AudioEngine {
        id: playerItem
    }

    function navigateTo(page, props) {
        pageStack.push(Qt.resolvedUrl(page), props)
    }

    function logout() {
        Settings.token = ""
        Api.logout()
        pageStack.clear()
        pageStack.push(Qt.resolvedUrl("LoginPage.qml"))
    }
}
