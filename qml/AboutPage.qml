import QtQuick
import QtQuick.Controls 2.15 as Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

Kirigami.ScrollablePage {
    title: "About"

    ColumnLayout {
        width: Math.min(parent.width - Kirigami.Units.gridUnit * 4,
                        Kirigami.Units.gridUnit * 24)
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: Kirigami.Units.smallSpacing

        Item { height: Kirigami.Units.largeSpacing; width: 1 }

        Kirigami.Heading {
            text: "Absigami"
            level: 1
            Layout.alignment: Qt.AlignHCenter
        }

        Controls.Label {
            text: aboutVersion
            font.bold: true
            Layout.alignment: Qt.AlignHCenter
        }

        Item { height: Kirigami.Units.largeSpacing; width: 1 }

        Kirigami.Separator { Layout.fillWidth: true }

        Kirigami.Heading {
            text: "Dependencies"
            level: 3
            leftPadding: Kirigami.Units.largeSpacing
            topPadding: Kirigami.Units.largeSpacing
        }

        Repeater {
            model: aboutDependencies

            RowLayout {
                width: parent.width
                spacing: Kirigami.Units.smallSpacing

                Controls.Label {
                    text: modelData.name + ":"
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                }

                Controls.Label {
                    text: modelData.version
                    font.bold: true
                }
            }
        }

        Item { height: Kirigami.Units.largeSpacing; width: 1 }
    }
}
