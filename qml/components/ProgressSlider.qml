import QtQuick
import QtQuick.Controls 2.15 as Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

Controls.Slider {
    id: root

    implicitHeight: 8
    Layout.fillWidth: true
    Layout.leftMargin: Kirigami.Units.largeSpacing
    Layout.rightMargin: Kirigami.Units.largeSpacing

    background: Rectangle {
        height: 3
        color: Kirigami.Theme.disabledTextColor
        radius: 2
        anchors.verticalCenter: parent.verticalCenter
        Rectangle {
            width: parent.width * (root.visualPosition)
            height: parent.height
            color: Kirigami.Theme.highlightColor
            radius: 2
        }
    }
}
