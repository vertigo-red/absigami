import QtQuick
import QtQuick.Controls 2.15 as Controls
import org.kde.kirigami as Kirigami

Controls.TabButton {
    id: root

    property string iconName: ""

    leftPadding: Kirigami.Units.gridUnit
    rightPadding: Kirigami.Units.gridUnit

    contentItem: Item {
        Row {
            spacing: Kirigami.Units.smallSpacing
            anchors.centerIn: parent

            Kirigami.Icon {
                source: root.iconName
                visible: root.iconName.length > 0
                implicitWidth: Kirigami.Units.iconSizes.small
                implicitHeight: Kirigami.Units.iconSizes.small
                anchors.verticalCenter: parent.verticalCenter
                color: root.checked ? Kirigami.Theme.highlightColor : Kirigami.Theme.textColor
            }

            Controls.Label {
                text: root.text
                font.weight: root.checked ? Font.Bold : Font.Normal
                color: root.checked ? Kirigami.Theme.highlightColor : Kirigami.Theme.textColor
                elide: Text.ElideRight
                anchors.verticalCenter: parent.verticalCenter
            }
        }
    }

    background: Rectangle {
        color: "transparent"

        Rectangle {
            anchors.fill: parent
            color: Kirigami.Theme.highlightColor
            opacity: root.checked ? 0.15 : (root.hovered ? 0.08 : 0)
            Behavior on opacity { NumberAnimation { duration: 150 } }
        }

        Rectangle {
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            height: 2
            color: root.checked ? Kirigami.Theme.highlightColor : "transparent"
            Behavior on color { ColorAnimation { duration: 150 } }
        }
    }
}
