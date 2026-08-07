import QtQuick
import QtQuick.Controls 2.15 as Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

RowLayout {
    id: root

    property double fraction: 0.0
    property bool showTextControls: false
    property string label: Math.round(root.fraction * 100) + "%"

    signal prevRequested()
    signal nextRequested()
    signal seekRequested(double fraction)
    signal fontUpRequested()
    signal fontDownRequested()
    signal markFinishedRequested()

    spacing: Kirigami.Units.smallSpacing

    Controls.ToolButton {
        icon.name: "go-previous"
        onClicked: root.prevRequested()
    }

    Controls.Slider {
        id: progressSlider
        Layout.fillWidth: true
        from: 0.0
        to: 1.0
        value: root.fraction
        onMoved: root.seekRequested(value)
    }

    Controls.ToolButton {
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

    Controls.Button {
        text: qsTr("Mark finished")
        onClicked: root.markFinishedRequested()
    }
}
