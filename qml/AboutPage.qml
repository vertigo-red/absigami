import QtQuick
import QtQuick.Controls 2.15 as Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

Kirigami.ScrollablePage {
    title: qsTr("About")

    ColumnLayout {
        width: Math.min(parent.width - Kirigami.Units.gridUnit * 4,
                        Kirigami.Units.gridUnit * 24)
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: Kirigami.Units.smallSpacing

        Item { height: Kirigami.Units.largeSpacing; width: 1 }

        Kirigami.Heading {
            text: qsTr("Absigami")
            level: 1
            Layout.alignment: Qt.AlignHCenter
        }

        Controls.Label {
            text: aboutVersion
            font.bold: true
            Layout.alignment: Qt.AlignHCenter
        }

        Item { height: Kirigami.Units.smallSpacing; width: 1 }

        Controls.Label {
            text: qsTr("\u00A9 2026 Markov Dmitry Mikhailovich")
            Layout.alignment: Qt.AlignHCenter
            opacity: 0.6
        }

        Kirigami.UrlButton {
            text: qsTr("https://gitlab.com/13werwolf13/absigami")
            url: "https://gitlab.com/13werwolf13/absigami"
            Layout.alignment: Qt.AlignHCenter
        }

        Controls.Label {
            text: qsTr("Licensed under the GNU General Public License v3")
            Layout.alignment: Qt.AlignHCenter
            opacity: 0.6
        }

        Item { height: Kirigami.Units.largeSpacing; width: 1 }

        Kirigami.Separator { Layout.fillWidth: true }

        Kirigami.Heading {
            text: qsTr("Dependencies")
            level: 3
            leftPadding: Kirigami.Units.largeSpacing
            topPadding: Kirigami.Units.largeSpacing
        }

        Repeater {
            model: aboutDependencies
            delegate: RowLayout {
                required property var modelData
                width: parent.width
                spacing: Kirigami.Units.smallSpacing
                Controls.Label {
                    text: modelData.name + ":"
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                }
                Kirigami.UrlButton {
                    visible: modelData.version.toString().startsWith("http")
                    text: modelData.name
                    url: modelData.version
                    font.bold: true
                }
                Controls.Label {
                    visible: !modelData.version.toString().startsWith("http")
                    text: modelData.version
                    font.bold: true
                }
            }
        }

        Item { height: Kirigami.Units.largeSpacing; width: 1 }
    }
}
