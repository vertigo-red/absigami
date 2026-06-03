import QtQuick
import QtQuick.Controls 2.15 as Controls
import QtQuick.Layouts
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

    globalDrawer: Kirigami.GlobalDrawer {
        id: drawer
        title: "Absigami"
        width: Kirigami.Units.gridUnit * 18

        ColumnLayout {
            width: parent ? parent.width : undefined
            spacing: Kirigami.Units.smallSpacing

            Kirigami.Heading {
                text: "Settings"
                level: 3
                leftPadding: Kirigami.Units.largeSpacing
                topPadding: Kirigami.Units.largeSpacing
                bottomPadding: 0
            }

            QtObject {
                id: settingsState
                property int saved: Api.savedSyncInterval()
            }
            property bool intervalDirty: intervalSpin.value !== settingsState.saved

            RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: Kirigami.Units.largeSpacing
                Layout.rightMargin: Kirigami.Units.largeSpacing
                spacing: Kirigami.Units.smallSpacing

                Controls.Label {
                    text: "Sync interval:"
                }

                Controls.SpinBox {
                    id: intervalSpin
                    from: 10
                    to: 300
                    stepSize: 10
                    value: settingsState.saved
                    editable: true
                    Layout.fillWidth: true
                    font.bold: intervalDirty

                    onValueModified: Api.setSyncInterval(value)
                }

                Controls.Label {
                    text: "sec"
                    font.bold: intervalDirty
                }
            }

            Item { height: Kirigami.Units.smallSpacing; width: parent.width }

            RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: Kirigami.Units.largeSpacing
                Layout.rightMargin: Kirigami.Units.largeSpacing
                spacing: Kirigami.Units.smallSpacing

                Controls.Button {
                    text: "Save"
                    enabled: intervalDirty
                    Layout.fillWidth: true
                    onClicked: {
                        settingsState.saved = intervalSpin.value
                        Api.saveSyncInterval()
                    }
                }

                Controls.Button {
                    text: "Reset"
                    onClicked: {
                        intervalSpin.value = 60
                        Api.resetSyncInterval()
                        settingsState.saved = 60
                    }
                }
            }

            Item { height: Kirigami.Units.smallSpacing; width: parent.width }

            RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: Kirigami.Units.largeSpacing
                Layout.rightMargin: Kirigami.Units.largeSpacing
                spacing: Kirigami.Units.smallSpacing

                Controls.Button {
                    icon.name: "system-log-out"
                    text: "Logout"
                    Layout.fillWidth: true
                    onClicked: {
                        drawer.close()
                        Api.stopAutoSync()
                        Api.clearPersistedCredentials()
                        Api.logout()
                        pageStack.clear()
                        pageStack.push(Qt.resolvedUrl("LoginPage.qml"))
                    }
                }
            }
        }
    }

    Component.onCompleted: {
        Api.restoreCredentials()
        if (Api.loggedIn) {
            Api.authorize()
        }
    }

    footer: Api.loggedIn && root.player.source !== "" ? playerBar : null

    readonly property QtObject playerBar: PlayerBar {
        player: root.player
    }

    Connections {
        target: Api
        function onLoginSuccess(token) {
            Api.persistCredentials()
            Api.startAutoSync()
            pageStack.clear()
            pageStack.push(Qt.resolvedUrl("HomePage.qml"))
        }
        function onAuthorizeSuccess() {
            Api.startAutoSync()
            pageStack.clear()
            pageStack.push(Qt.resolvedUrl("HomePage.qml"))
        }
        function onAuthorizeError(msg) {
            pageStack.clear()
            pageStack.push(Qt.resolvedUrl("LoginPage.qml"), { errorMessage: msg })
        }
    }

    AudioEngine {
        id: playerItem
    }
}
