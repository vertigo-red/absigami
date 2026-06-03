import QtQuick
import QtQuick.Controls 2.15 as Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

Controls.Control {
    id: root

    property QtObject player: null

    padding: Kirigami.Units.smallSpacing
    Kirigami.Theme.colorSet: Kirigami.Theme.Header

    contentItem: ColumnLayout {
        spacing: 0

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

        Controls.Slider {
            id: seekSlider
            Layout.fillWidth: true
            from: 0; to: player.duration || 1
            value: player.position
            enabled: player.seekable

            onMoved: player.seek(value)

            background: Rectangle {
                height: 4
                color: Kirigami.Theme.disabledTextColor
                radius: 2
                Rectangle {
                    width: seekSlider.visualPosition * parent.width
                    height: parent.height
                    color: Kirigami.Theme.highlightColor
                    radius: 2
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing

            Controls.Label {
                text: formatTime(player.position)
                color: Kirigami.Theme.textColor
                font.pointSize: Kirigami.Theme.defaultFont.pointSize - 2
            }

            Item { Layout.fillWidth: true }

            Controls.ToolButton {
                icon.name: player.playing ? "media-playback-pause" : "media-playback-start"
                onClicked: player.playing ? player.pause() : player.play()
            }

            Item { Layout.fillWidth: true }

            Controls.Label {
                text: formatTime(player.duration)
                color: Kirigami.Theme.textColor
                font.pointSize: Kirigami.Theme.defaultFont.pointSize - 2
            }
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
