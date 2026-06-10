import QtQuick
import QtQuick.Controls 2.15 as Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

Controls.Control {
    id: root

    property QtObject player: null
    property bool playerLocked: false

    padding: Kirigami.Units.smallSpacing
    Kirigami.Theme.colorSet: Kirigami.Theme.Header

    contentItem: ColumnLayout {
        spacing: 2

        Controls.Label {
            text: player.currentTitle || ""
            color: Kirigami.Theme.textColor
            font.pointSize: Kirigami.Theme.defaultFont.pointSize - 1
            elide: Text.ElideRight
            Layout.fillWidth: true
            Layout.leftMargin: Kirigami.Units.largeSpacing
            Layout.rightMargin: Kirigami.Units.largeSpacing
            visible: text !== ""
        }

        Controls.Label {
            text: player.currentTrackName || ""
            color: Kirigami.Theme.disabledTextColor
            font.pointSize: Kirigami.Theme.defaultFont.pointSize - 2
            elide: Text.ElideRight
            Layout.fillWidth: true
            Layout.leftMargin: Kirigami.Units.largeSpacing
            Layout.rightMargin: Kirigami.Units.largeSpacing
            visible: text !== ""
        }

        Controls.Slider {
            id: bookSlider
            from: 0; to: player.bookDuration > 0 ? player.bookDuration : 1
            value: player.bookPosition
            enabled: false
            Layout.fillWidth: true
            Layout.leftMargin: Kirigami.Units.largeSpacing
            Layout.rightMargin: Kirigami.Units.largeSpacing
            implicitHeight: 8

            background: Rectangle {
                height: 3
                color: Kirigami.Theme.disabledTextColor
                radius: 2
                anchors.verticalCenter: parent.verticalCenter
                Rectangle {
                    width: parent.width * (bookSlider.visualPosition)
                    height: parent.height
                    color: Kirigami.Theme.highlightColor
                    radius: 2
                }
            }
        }

        Controls.Slider {
            id: chapterSlider
            from: 0; to: player.duration || 1
            value: player.position
            enabled: player.seekable && !root.playerLocked
            Layout.fillWidth: true
            Layout.leftMargin: Kirigami.Units.largeSpacing
            Layout.rightMargin: Kirigami.Units.largeSpacing
            implicitHeight: 8

            onMoved: player.seek(value)

            background: Rectangle {
                height: 3
                color: Kirigami.Theme.disabledTextColor
                radius: 2
                anchors.verticalCenter: parent.verticalCenter
                Rectangle {
                    width: parent.width * (chapterSlider.visualPosition)
                    height: parent.height
                    color: Kirigami.Theme.highlightColor
                    radius: 2
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing

            Item { Layout.fillWidth: true }

            Controls.ToolButton {
                text: "-10"
                implicitWidth: Kirigami.Units.iconSizes.medium
                implicitHeight: Kirigami.Units.iconSizes.medium
                enabled: !root.playerLocked
                onClicked: player.seek(Math.max(0, player.position - 10000))
            }

            Controls.ToolButton {
                icon.name: player.playing ? "media-playback-pause" : "media-playback-start"
                implicitWidth: Kirigami.Units.iconSizes.medium
                implicitHeight: Kirigami.Units.iconSizes.medium
                onClicked: player.playing ? player.pause() : player.play()
            }

            Controls.ToolButton {
                icon.name: "media-playback-stop"
                implicitWidth: Kirigami.Units.iconSizes.medium
                implicitHeight: Kirigami.Units.iconSizes.medium
                onClicked: player.stopPlayback()
            }

            Controls.ToolButton {
                text: "+10"
                implicitWidth: Kirigami.Units.iconSizes.medium
                implicitHeight: Kirigami.Units.iconSizes.medium
                enabled: !root.playerLocked
                onClicked: player.seek(Math.min(player.duration, player.position + 10000))
            }

            Item { Layout.fillWidth: true }
        }

        Controls.Label {
            text: formatTime(player.position) + " / " + formatTime(player.duration) + " | " + formatTime(player.bookPosition) + " / " + formatTime(player.bookDuration)
            color: Kirigami.Theme.textColor
            font.pointSize: Kirigami.Theme.defaultFont.pointSize - 2
            Layout.alignment: Qt.AlignHCenter
        }
    }

    function formatTime(ms) {
        var secs = Math.floor(ms / 1000)
        var h = Math.floor(secs / 3600)
        var m = Math.floor((secs % 3600) / 60)
        var s = secs % 60
        if (h > 0)
            return h + ":" + (m < 10 ? "0" : "") + m + ":" + (s < 10 ? "0" : "") + s
        return m + ":" + (s < 10 ? "0" : "") + s
    }
}
