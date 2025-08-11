import QtQuick
import QtQuick.Controls 2.15
import org.kde.kirigami as Kirigami
import abs 1.0

Kirigami.Page {
    title: "Libraries"

    Kirigami.Action {
        text: "Exit"
        icon.name: "system-log-out"
        onTriggered: Kirigami.ApplicationWindow.window.logout()
    }

    Label {
        anchors.centerIn: parent
        text: "Hi, " + (Settings.username || "anon")
    }
}
