import QtQuick
import org.kde.kirigami as Kirigami
import abs 1.0

Kirigami.ApplicationWindow {
    id: root
    title: "Audiobookshelf native client"
    width: 450; height: 650; visible: true

    pageStack.initialPage: Qt.resolvedUrl(
        Settings.loggedIn ? "HomePage.qml" : "LoginPage.qml"
    )

    function onLoginSuccess(token) {
        Settings.token = token
        pageStack.clear()
        pageStack.push(Qt.resolvedUrl("HomePage.qml"))
    }

    function logout() {
        Settings.token = ""
        pageStack.clear()
        pageStack.push(Qt.resolvedUrl("LoginPage.qml"))
    }
}
