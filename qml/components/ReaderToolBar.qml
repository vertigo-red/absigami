import QtQuick
import QtQuick.Controls 2.15 as Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

RowLayout {
    id: root

    property double fraction: 0.0
    property bool showTextControls: false
    property bool showRsvpControls: false
    property bool rsvpActive: false
    property bool rsvpPlaying: false
    property int rsvpWpm: 250
    property string label: Math.round(root.fraction * 100) + "%"

    signal prevRequested()
    signal nextRequested()
    signal seekRequested(double fraction)
    signal fontUpRequested()
    signal fontDownRequested()
    signal rsvpPlayRequested()
    signal rsvpPrevWordRequested()
    signal rsvpNextWordRequested()
    signal rsvpWpmRequested(int wpm)

    spacing: Kirigami.Units.smallSpacing

    Controls.ToolButton {
        visible: !root.rsvpActive
        icon.name: "go-previous"
        onClicked: root.prevRequested()
    }

    Controls.Slider {
        Layout.fillWidth: true
        from: 0.0
        to: 1.0
        value: root.fraction
        onMoved: root.seekRequested(value)
    }

    Controls.ToolButton {
        visible: !root.rsvpActive
        icon.name: "go-next"
        onClicked: root.nextRequested()
    }

    Controls.Label {
        text: root.label
        color: Kirigami.Theme.disabledTextColor
        font.pointSize: Kirigami.Theme.defaultFont.pointSize - 1
    }

    Item {
        Layout.fillWidth: true
    }

    RowLayout {
        visible: root.showRsvpControls
        spacing: Kirigami.Units.smallSpacing

        Controls.ToolButton {
            visible: root.rsvpActive
            enabled: !root.rsvpPlaying
            icon.name: "go-previous"
            onClicked: root.rsvpPrevWordRequested()
        }

        Controls.ToolButton {
            visible: root.rsvpActive
            icon.name: root.rsvpPlaying ? "media-playback-pause" : "media-playback-start"
            onClicked: root.rsvpPlayRequested()
        }

        Controls.ToolButton {
            visible: root.rsvpActive
            enabled: !root.rsvpPlaying
            icon.name: "go-next"
            onClicked: root.rsvpNextWordRequested()
        }

        Controls.SpinBox {
            visible: root.rsvpActive
            from: 80
            to: 900
            stepSize: 25
            value: root.rsvpWpm
            Layout.preferredWidth: 90
            onValueModified: root.rsvpWpmRequested(value)
        }

        Controls.Label {
            visible: root.rsvpActive
            text: qsTr("wpm")
            color: Kirigami.Theme.disabledTextColor
            font.pointSize: Kirigami.Theme.defaultFont.pointSize - 1
        }
    }

    RowLayout {
        visible: root.showTextControls
        spacing: Kirigami.Units.smallSpacing

        Controls.ToolButton {
            icon.name: "zoom-out"
            onClicked: root.fontDownRequested()
        }

        Controls.ToolButton {
            icon.name: "zoom-in"
            onClicked: root.fontUpRequested()
        }
    }
}
