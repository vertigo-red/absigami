import QtQuick
import QtQuick.Controls 2.15 as Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

Kirigami.AbstractCard {
    id: root

    property string title: ""
    property string subtitle: ""
    property string unnamedText: qsTr("(unnamed)")

    signal activated()

    contentItem: ColumnLayout {
        Layout.leftMargin: Kirigami.Units.largeSpacing
        Layout.rightMargin: Kirigami.Units.largeSpacing
        spacing: Kirigami.Units.smallSpacing

        Controls.Label {
            text: root.title || root.unnamedText
            font.weight: Font.Bold
            elide: Text.ElideRight
            Layout.fillWidth: true
        }

        Controls.Label {
            text: root.subtitle
            color: Kirigami.Theme.disabledTextColor
            Layout.fillWidth: true
        }
    }

    onClicked: root.activated()
}
