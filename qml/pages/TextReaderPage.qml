import QtQuick
import QtQuick.Controls 2.15 as Controls
import QtQuick.Layouts
import abs.reader
import org.kde.kirigami as Kirigami

Item {
    id: root

    property string source: ""
    property string format: ""
    property double targetFraction: 0.0
    property bool rsvpActive: doc.rsvpActive
    property bool rsvpPlaying: doc.rsvpPlaying
    property double fraction: doc.rsvpActive ? doc.rsvpFraction
        : (doc.ready ? doc.fraction : 0.0)
    property bool supportsFontSize: !doc.rsvpActive
    property bool supportsRsvp: true

    function nextPage() {
        if (!doc.ready)
            return
        if (doc.rsvpActive)
            doc.rsvpNextWord()
        else
            doc.next()
    }

    function prevPage() {
        if (!doc.ready)
            return
        if (doc.rsvpActive)
            doc.rsvpPrevWord()
        else
            doc.prev()
    }

    function goToFraction(f) {
        if (!doc.ready)
            return
        if (doc.rsvpActive)
            doc.setRsvpFraction(f)
        else
            doc.goToFraction(f)
    }

    function toggleRsvp() {
        if (doc.ready)
            doc.rsvpActive = !doc.rsvpActive
    }

    function rsvpTogglePlay() {
        if (doc.ready)
            doc.rsvpToggle()
    }

    function setRsvpWpm(wpm) {
        doc.setRsvpWpm(wpm)
    }

    function fontUp() {
        doc.setFontSize(doc.fontSize + 1.0)
    }

    function fontDown() {
        doc.setFontSize(doc.fontSize - 1.0)
    }

    TextBookDocument {
        id: doc
        source: root.source
        format: root.format !== "" ? root.format
            : (root.source.length > 4
                && root.source.slice(-4).toLowerCase() === ".fb2" ? "fb2" : "epub")
        viewportWidth: viewport.width
        viewportHeight: viewport.height
        pageTheme: AppSettings.readerPageTheme
        rsvpWpm: AppSettings.readerRsvpWpm
    }

    Item {
        id: viewport
        anchors.fill: parent
        clip: true

        BookPageItem {
            anchors.fill: parent
            image: doc.image
            visible: !doc.rsvpActive
        }

        Rectangle {
            anchors.fill: parent
            color: AppSettings.readerPageTheme === 1
                ? Kirigami.Theme.backgroundColor
                : (AppSettings.readerPageTheme === 2 ? "#F5EFDE" : "white")
            visible: doc.rsvpActive
        }

        ColumnLayout {
            id: rsvpColumn
            anchors.fill: parent
            anchors.margins: Kirigami.Units.smallSpacing
            visible: doc.rsvpActive
            spacing: Kirigami.Units.smallSpacing

            property int rsvpFontPointSize: Math.max(8, Math.round(
                Math.min(Qt.application.font.pointSize * 3, 36)
                * Math.min(viewport.width / 800, viewport.height / 600)))
            property color rsvpWordColor: AppSettings.readerPageTheme === 1
                ? Kirigami.Theme.textColor
                : (AppSettings.readerPageTheme === 2
                    ? "#3B3B3B" : "black")
            Item { Layout.fillHeight: true }

            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: pivotText.implicitHeight
                    + Kirigami.Units.smallSpacing

                Controls.Label {
                    id: prefixText
                    anchors.left: parent.left
                    anchors.right: pivotBox.left
                    anchors.verticalCenter: parent.verticalCenter
                    horizontalAlignment: Text.AlignRight
                    text: doc.rsvpPrefix
                    wrapMode: Text.NoWrap
                    elide: Text.ElideLeft
                    font.bold: true
                    font.pointSize: rsvpColumn.rsvpFontPointSize
                    color: rsvpWordColor
                }

                Rectangle {
                    id: pivotBox
                    anchors.centerIn: parent
                    width: pivotText.implicitWidth
                        + Kirigami.Units.smallSpacing
                    height: pivotText.implicitHeight
                        + Kirigami.Units.smallSpacing
                    color: "#E53935"
                    radius: Kirigami.Units.smallSpacing / 2

                    Controls.Label {
                        id: pivotText
                        anchors.centerIn: parent
                        text: doc.rsvpPivot
                        wrapMode: Text.NoWrap
                        font.bold: true
                        font.pointSize: rsvpColumn.rsvpFontPointSize
                        color: "white"
                    }
                }

                Controls.Label {
                    id: suffixText
                    anchors.left: pivotBox.right
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    horizontalAlignment: Text.AlignLeft
                    text: doc.rsvpSuffix
                    wrapMode: Text.NoWrap
                    elide: Text.ElideRight
                    font.bold: true
                    font.pointSize: rsvpColumn.rsvpFontPointSize
                    color: rsvpWordColor
                }
            }

            Controls.Label {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                text: (doc.rsvpIndex + 1) + " / " + doc.rsvpWordCount
                color: AppSettings.readerPageTheme === 1
                    ? Kirigami.Theme.disabledTextColor
                    : "#777777"
                font.pointSize: Kirigami.Theme.defaultFont.pointSize - 1
            }

            Item { Layout.fillHeight: true }
        }

        Controls.BusyIndicator {
            anchors.centerIn: parent
            visible: !doc.ready && doc.error === ""
        }

        Controls.Label {
            anchors.centerIn: parent
            text: doc.error
            visible: doc.error !== ""
            wrapMode: Text.Wrap
            color: Kirigami.Theme.disabledTextColor
        }
    }

    onTargetFractionChanged: {
        if (doc.ready && targetFraction > 0) {
            if (doc.rsvpActive)
                doc.setRsvpFraction(targetFraction)
            else
                doc.goToFraction(targetFraction)
        }
    }

    Connections {
        target: doc
        function onReadyChanged() {
            if (doc.ready && root.targetFraction > 0) {
                if (doc.rsvpActive)
                    doc.setRsvpFraction(root.targetFraction)
                else
                    doc.goToFraction(root.targetFraction)
            }
        }
    }
}
