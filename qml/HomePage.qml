import QtQuick
import QtQuick.Controls 2.15 as Controls
import org.kde.kirigami as Kirigami
import abs 1.0

Kirigami.ScrollablePage {
    id: page
    title: "Libraries"

    leftPadding: 0; rightPadding: 0
    topPadding: 0; bottomPadding: 0

    actions: [
        Kirigami.Action {
            icon.name: "system-log-out"
            text: "Logout"
            onTriggered: {
                Api.clearPersistedCredentials()
                Api.logout()
                pageStack.clear()
                pageStack.push(Qt.resolvedUrl("LoginPage.qml"))
            }
        }
    ]

    Kirigami.CardsListView {
        id: libList
        model: ListModel { id: libModel }

        delegate: Kirigami.AbstractCard {
            contentItem: Item {
                implicitWidth: delegateLabel.implicitWidth + Kirigami.Units.largeSpacing * 2
                implicitHeight: delegateLabel.implicitHeight + Kirigami.Units.largeSpacing * 2

                Controls.Label {
                    id: delegateLabel
                    anchors {
                        left: parent.left; leftMargin: Kirigami.Units.largeSpacing
                        right: parent.right; rightMargin: Kirigami.Units.largeSpacing
                        verticalCenter: parent.verticalCenter
                    }
                    text: model.name || "(unnamed)"
                    elide: Text.ElideRight
                    font.pointSize: Kirigami.Theme.defaultFont.pointSize + 2
                }
            }

            onClicked: pageStack.push(Qt.resolvedUrl("LibraryPage.qml"), {
                libraryId: model.id,
                libraryName: model.name
            })
        }

        Kirigami.PlaceholderMessage {
            anchors.centerIn: parent
            visible: libModel.count === 0
            text: "No libraries found"
        }
    }

    Component.onCompleted: {
        Api.fetchLibraries()
    }

    Connections {
        target: Api
        function onLibrariesFetched(libs) {
            libModel.clear()
            for (var i = 0; i < libs.length; ++i)
                libModel.append(libs[i])
        }
        function onRequestError(msg) {
            console.warn("API error:", msg)
        }
    }
}
