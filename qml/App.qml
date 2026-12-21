import QtQuick
import QtQuick.Controls 2.15 as Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "components"
import "services"

Kirigami.ApplicationWindow {
    id: root
    title: qsTr("Absigami")
    width: 480; height: 720; minimumWidth: 360; minimumHeight: 480
    visible: true

    readonly property QtObject player: playerItem

    Connections {
        target: singleInstance
        function onRaiseRequested() {
            root.raise()
            root.requestActivate()
        }
        function onUrlReceived(url) {
            root.raise()
            root.requestActivate()
        }
    }

    function formatBytes(bytes) {
        if (bytes <= 0) return "0 B"
        var units = ["B", "KB", "MB", "GB"]
        var i = Math.floor(Math.log(bytes) / Math.log(1024))
        if (i >= units.length) i = units.length - 1
        return (bytes / Math.pow(1024, i)).toFixed(i > 0 ? 1 : 0) + " " + units[i]
    }

    pageStack.initialPage: Qt.resolvedUrl("pages/LoginPage.qml")

    globalDrawer: Kirigami.GlobalDrawer {
        id: drawer
    title: qsTr("Absigami")
        width: Kirigami.Units.gridUnit * 18

        ColumnLayout {
            width: parent ? parent.width : undefined
            spacing: Kirigami.Units.smallSpacing

            Item { height: Kirigami.Units.smallSpacing; width: parent.width }

            Kirigami.Heading {
                text: qsTr("Absigami")
                level: 2
                leftPadding: Kirigami.Units.largeSpacing
                rightPadding: Kirigami.Units.largeSpacing
                elide: Text.ElideRight
                opacity: 0.9
            }

            Controls.Label {
                leftPadding: Kirigami.Units.largeSpacing
                rightPadding: Kirigami.Units.largeSpacing
                text: qsTr("User: %1").arg(Api.username)
                font.weight: Font.Bold
                elide: Text.ElideRight
                visible: Api.loggedIn || Api.offlineMode
            }

            Controls.Label {
                leftPadding: Kirigami.Units.largeSpacing
                rightPadding: Kirigami.Units.largeSpacing
                text: qsTr("Server: <a href='%1'>%2</a>").arg(AppSettings.serverUrl).arg(AppSettings.serverUrl.replace(/^https?:\/\//, ''))
                textFormat: Text.RichText
                onLinkActivated: Qt.openUrlExternally(link)
                font.weight: Font.Bold
                elide: Text.ElideRight
                visible: Api.loggedIn || Api.offlineMode
            }

            Item { height: Kirigami.Units.smallSpacing; width: parent.width }

            Kirigami.Separator { Layout.fillWidth: true; visible: Api.loggedIn || Api.offlineMode }

            Item { height: Kirigami.Units.smallSpacing; width: parent.width }

            Kirigami.Heading {
                text: qsTr("Settings")
                level: 3
                leftPadding: Kirigami.Units.largeSpacing
                topPadding: Kirigami.Units.largeSpacing
                bottomPadding: 0
            }

            QtObject {
                id: settingsState
                property int saved: AppSettings.savedSyncInterval()
                property int savedProgress: AppSettings.savedProgressInterval()
                property bool savedPlayerLock: AppSettings.savedPlayerLocked()
                property int savedSeekStep: AppSettings.savedSeekStepSeconds()
                property bool savedSleepTimerEnabled: AppSettings.savedSleepTimerEnabled()
                property int savedSleepTimerMinutes: AppSettings.savedSleepTimerMinutes()
                property bool savedSleepTimerTrackActivity: AppSettings.savedSleepTimerTrackActivity()
                property int savedReaderTheme: AppSettings.savedReaderPageTheme()
                property int savedReaderRsvpWpm: AppSettings.savedReaderRsvpWpm()
                property int savedAutoCacheMode: AppSettings.savedAutoCacheMode()
                property int savedAutoCleanupMode: AppSettings.savedAutoCleanupMode()
                property int savedAutoCleanupDelay: AppSettings.savedAutoCleanupDelaySeconds()
                property int savedAutoCleanupPeriod: AppSettings.savedAutoCleanupUnusedPeriod()
                property bool intervalDirty: intervalSpin.value !== saved
                property bool progressIntervalDirty: progressIntervalSpin.value !== savedProgress
                property bool playerLockDirty: playerLockCheck.checked !== savedPlayerLock
                property bool seekStepDirty: seekStepSpin.value !== savedSeekStep
                property bool sleepTimerEnabledDirty: sleepTimerCheck.checked !== savedSleepTimerEnabled
                property bool sleepTimerDirty: sleepTimerSpin.value !== savedSleepTimerMinutes
                property bool sleepTimerTrackDirty: sleepTimerTrackCheck.checked !== savedSleepTimerTrackActivity
                property bool readerThemeDirty: themeCombo.currentIndex !== savedReaderTheme
                property bool readerRsvpWpmDirty: rsvpWpmSpin.value !== savedReaderRsvpWpm
                property bool autoCacheModeDirty: autoCacheCombo.currentIndex !== savedAutoCacheMode
                property bool autoCleanupModeDirty: autoCleanupCombo.currentIndex !== savedAutoCleanupMode
                property bool autoCleanupDelayDirty: autoCleanupDelaySpin.value !== savedAutoCleanupDelay
                property bool autoCleanupPeriodDirty: autoCleanupPeriodCombo.currentIndex !== savedAutoCleanupPeriod
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: Kirigami.Units.largeSpacing
                Layout.rightMargin: Kirigami.Units.largeSpacing
                spacing: Kirigami.Units.smallSpacing

                Controls.Label {
                    text: qsTr("Sync interval:")
                }

                Controls.SpinBox {
                    id: intervalSpin
                    from: 10
                    to: 300
                    stepSize: 10
                    value: settingsState.saved
                    editable: true
                    Layout.fillWidth: true
                    font.bold: settingsState.intervalDirty

                    onValueModified: AppSettings.syncInterval = value
                }

                Controls.Label {
                    text: qsTr("sec")
                    font.bold: settingsState.intervalDirty
                }
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: Kirigami.Units.largeSpacing
                Layout.rightMargin: Kirigami.Units.largeSpacing
                spacing: Kirigami.Units.smallSpacing

                Controls.Label {
                    text: qsTr("Progress interval:")
                }

                Controls.SpinBox {
                    id: progressIntervalSpin
                    from: 5
                    to: 300
                    stepSize: 5
                    value: settingsState.savedProgress
                    editable: true
                    Layout.fillWidth: true
                    font.bold: settingsState.progressIntervalDirty

                    onValueModified: AppSettings.progressInterval = value
                }

                Controls.Label {
                    text: qsTr("sec")
                    font.bold: settingsState.progressIntervalDirty
                }
            }

            Item { height: Kirigami.Units.smallSpacing; width: parent.width }

            Kirigami.Separator { Layout.fillWidth: true }

            Kirigami.Heading {
                text: qsTr("Player")
                level: 3
                leftPadding: Kirigami.Units.largeSpacing
                topPadding: Kirigami.Units.largeSpacing
                bottomPadding: 0
            }

            Controls.CheckBox {
                id: playerLockCheck
                text: qsTr("Lock player controls (except play/pause)")
                leftPadding: Kirigami.Units.largeSpacing
                rightPadding: Kirigami.Units.largeSpacing
                Layout.fillWidth: true
                Component.onCompleted: checked = settingsState.savedPlayerLock
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: Kirigami.Units.largeSpacing
                Layout.rightMargin: Kirigami.Units.largeSpacing
                spacing: Kirigami.Units.smallSpacing

                Controls.Label {
                    text: qsTr("Seek step:")
                }

                Controls.SpinBox {
                    id: seekStepSpin
                    from: 10
                    to: 60
                    stepSize: 5
                    value: settingsState.savedSeekStep
                    editable: true
                    Layout.fillWidth: true
                    font.bold: settingsState.seekStepDirty

                    onValueModified: AppSettings.seekStepSeconds = value
                }

                Controls.Label {
                    text: qsTr("sec")
                    font.bold: settingsState.seekStepDirty
                }
            }

            Item { height: Kirigami.Units.smallSpacing; width: parent.width }

            Kirigami.Separator { Layout.fillWidth: true }

            Kirigami.Heading {
                text: qsTr("Sleep Timer")
                level: 3
                leftPadding: Kirigami.Units.largeSpacing
                topPadding: Kirigami.Units.largeSpacing
                bottomPadding: 0
            }

            Controls.CheckBox {
                id: sleepTimerCheck
                text: qsTr("Enable sleep timer")
                leftPadding: Kirigami.Units.largeSpacing
                rightPadding: Kirigami.Units.largeSpacing
                Layout.fillWidth: true
                Component.onCompleted: checked = settingsState.savedSleepTimerEnabled
            }

            RowLayout {
                visible: sleepTimerCheck.checked
                Layout.fillWidth: true
                Layout.leftMargin: Kirigami.Units.largeSpacing
                Layout.rightMargin: Kirigami.Units.largeSpacing
                spacing: Kirigami.Units.smallSpacing

                Controls.SpinBox {
                    id: sleepTimerSpin
                    from: 1
                    to: 120
                    stepSize: 5
                    value: settingsState.savedSleepTimerMinutes
                    editable: true
                    Layout.fillWidth: true
                    font.bold: settingsState.sleepTimerDirty

                    onValueModified: AppSettings.sleepTimerMinutes = value
                }

                Controls.Label {
                    text: qsTr("min")
                    font.bold: settingsState.sleepTimerDirty
                }
            }

            Controls.CheckBox {
                id: sleepTimerTrackCheck
                visible: sleepTimerCheck.checked
                text: qsTr("Track user activity")
                leftPadding: Kirigami.Units.largeSpacing
                rightPadding: Kirigami.Units.largeSpacing
                Layout.fillWidth: true
                Component.onCompleted: checked = settingsState.savedSleepTimerTrackActivity
            }

            Item { height: Kirigami.Units.smallSpacing; width: parent.width }

            Kirigami.Separator { Layout.fillWidth: true }

            Kirigami.Heading {
                text: qsTr("Reader")
                level: 3
                leftPadding: Kirigami.Units.largeSpacing
                topPadding: Kirigami.Units.largeSpacing
                bottomPadding: 0
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: Kirigami.Units.largeSpacing
                Layout.rightMargin: Kirigami.Units.largeSpacing
                spacing: Kirigami.Units.smallSpacing

                Controls.Label {
                    text: qsTr("Page theme:")
                }

                Controls.ComboBox {
                    id: themeCombo
                    model: [qsTr("Light"), qsTr("Dark"), qsTr("Natural")]
                    Layout.fillWidth: true
                    font.bold: settingsState.readerThemeDirty
                    Component.onCompleted: currentIndex = settingsState.savedReaderTheme

                    onActivated: AppSettings.readerPageTheme = currentIndex
                }
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: Kirigami.Units.largeSpacing
                Layout.rightMargin: Kirigami.Units.largeSpacing
                spacing: Kirigami.Units.smallSpacing

                Controls.Label {
                    text: qsTr("RSVP speed:")
                }

                Controls.SpinBox {
                    id: rsvpWpmSpin
                    from: 80
                    to: 900
                    stepSize: 25
                    value: settingsState.savedReaderRsvpWpm
                    Layout.fillWidth: true
                    font.bold: settingsState.readerRsvpWpmDirty

                    onValueModified: AppSettings.readerRsvpWpm = value
                }

                Controls.Label {
                    text: qsTr("wpm")
                }
            }

            Item { height: Kirigami.Units.smallSpacing; width: parent.width }

            Kirigami.Separator { Layout.fillWidth: true }

            Kirigami.Heading {
                text: qsTr("Media Cache")
                level: 3
                leftPadding: Kirigami.Units.largeSpacing
                topPadding: Kirigami.Units.largeSpacing
                bottomPadding: 0
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: Kirigami.Units.largeSpacing
                Layout.rightMargin: Kirigami.Units.largeSpacing
                spacing: Kirigami.Units.smallSpacing

                Controls.Label {
                    text: qsTr("Automatically cache:")
                }

                Controls.ComboBox {
                    id: autoCacheCombo
                    model: [qsTr("Off"), qsTr("On"), qsTr("Text books only"), qsTr("Audio books only")]
                    Layout.fillWidth: true
                    font.bold: settingsState.autoCacheModeDirty
                    Component.onCompleted: currentIndex = settingsState.savedAutoCacheMode

                    onActivated: AppSettings.autoCacheMode = currentIndex
                }
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: Kirigami.Units.largeSpacing
                Layout.rightMargin: Kirigami.Units.largeSpacing
                spacing: Kirigami.Units.smallSpacing

                Controls.Label {
                    text: qsTr("Auto cleanup:")
                }

                Controls.ComboBox {
                    id: autoCleanupCombo
                    model: [qsTr("Off"), qsTr("After finishing"), qsTr("Unused media")]
                    Layout.fillWidth: true
                    font.bold: settingsState.autoCleanupModeDirty
                    Component.onCompleted: currentIndex = settingsState.savedAutoCleanupMode

                    onActivated: AppSettings.autoCleanupMode = currentIndex
                }
            }

            RowLayout {
                visible: autoCleanupCombo.currentIndex === 1
                Layout.fillWidth: true
                Layout.leftMargin: Kirigami.Units.largeSpacing
                Layout.rightMargin: Kirigami.Units.largeSpacing
                spacing: Kirigami.Units.smallSpacing

                Controls.Label {
                    text: qsTr("Delete after finishing:")
                }

                Controls.SpinBox {
                    id: autoCleanupDelaySpin
                    from: 1
                    to: 3600
                    stepSize: 1
                    value: settingsState.savedAutoCleanupDelay
                    editable: true
                    Layout.fillWidth: true
                    font.bold: settingsState.autoCleanupDelayDirty

                    onValueModified: AppSettings.autoCleanupDelaySeconds = value
                }

                Controls.Label {
                    text: qsTr("sec")
                    font.bold: settingsState.autoCleanupDelayDirty
                }
            }

            RowLayout {
                visible: autoCleanupCombo.currentIndex === 2
                Layout.fillWidth: true
                Layout.leftMargin: Kirigami.Units.largeSpacing
                Layout.rightMargin: Kirigami.Units.largeSpacing
                spacing: Kirigami.Units.smallSpacing

                Controls.Label {
                    text: qsTr("Delete unused after:")
                }

                Controls.ComboBox {
                    id: autoCleanupPeriodCombo
                    model: [qsTr("Week"), qsTr("Month"), qsTr("Year")]
                    Layout.fillWidth: true
                    font.bold: settingsState.autoCleanupPeriodDirty
                    Component.onCompleted: currentIndex = settingsState.savedAutoCleanupPeriod

                    onActivated: AppSettings.autoCleanupUnusedPeriod = currentIndex
                }
            }

            Controls.Label {
                text: qsTr("Cached: %1").arg(formatBytes(Api.mediaCacheSize))
                leftPadding: Kirigami.Units.largeSpacing
                rightPadding: Kirigami.Units.largeSpacing
                color: Kirigami.Theme.disabledTextColor
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: Kirigami.Units.largeSpacing
                Layout.rightMargin: Kirigami.Units.largeSpacing
                spacing: Kirigami.Units.smallSpacing

                Controls.Button {
                    icon.name: "edit-delete"
                    text: qsTr("Clear Cache")
                    Layout.fillWidth: true
                    onClicked: {
                        Api.clearMediaCache()
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: Kirigami.Units.largeSpacing
                Layout.rightMargin: Kirigami.Units.largeSpacing
                spacing: Kirigami.Units.smallSpacing

                Controls.Button {
                    icon.name: "media-playback-stop"
                    text: qsTr("Clear Finished Cache")
                    Layout.fillWidth: true
                    onClicked: {
                        Api.clearFinishedMediaCache()
                    }
                }
            }

            Item { height: Kirigami.Units.smallSpacing; width: parent.width }

            RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: Kirigami.Units.largeSpacing
                Layout.rightMargin: Kirigami.Units.largeSpacing
                spacing: Kirigami.Units.smallSpacing

                Controls.Button {
                    text: qsTr("Save")
                    enabled: settingsState.intervalDirty || settingsState.progressIntervalDirty || settingsState.playerLockDirty || settingsState.seekStepDirty || settingsState.sleepTimerEnabledDirty || settingsState.sleepTimerDirty || settingsState.sleepTimerTrackDirty || settingsState.readerThemeDirty || settingsState.autoCacheModeDirty || settingsState.autoCleanupModeDirty || settingsState.autoCleanupDelayDirty || settingsState.autoCleanupPeriodDirty
                    Layout.fillWidth: true
                    onClicked: {
                        if (settingsState.intervalDirty) {
                            settingsState.saved = intervalSpin.value
                            AppSettings.saveSyncInterval()
                        }
                        if (settingsState.progressIntervalDirty) {
                            settingsState.savedProgress = progressIntervalSpin.value
                            AppSettings.saveProgressInterval()
                        }
                        if (settingsState.playerLockDirty) {
                            settingsState.savedPlayerLock = playerLockCheck.checked
                            AppSettings.playerLocked = playerLockCheck.checked
                            AppSettings.savePlayerLocked()
                        }
                        if (settingsState.seekStepDirty) {
                            settingsState.savedSeekStep = seekStepSpin.value
                            AppSettings.seekStepSeconds = seekStepSpin.value
                            AppSettings.saveSeekStepSeconds()
                        }
                        if (settingsState.sleepTimerEnabledDirty) {
                            settingsState.savedSleepTimerEnabled = sleepTimerCheck.checked
                            AppSettings.sleepTimerEnabled = sleepTimerCheck.checked
                            AppSettings.saveSleepTimerEnabled()
                        }
                        if (settingsState.sleepTimerDirty) {
                            settingsState.savedSleepTimerMinutes = sleepTimerSpin.value
                            AppSettings.sleepTimerMinutes = sleepTimerSpin.value
                            AppSettings.saveSleepTimerMinutes()
                        }
                        if (settingsState.sleepTimerTrackDirty) {
                            settingsState.savedSleepTimerTrackActivity = sleepTimerTrackCheck.checked
                            AppSettings.sleepTimerTrackActivity = sleepTimerTrackCheck.checked
                            AppSettings.saveSleepTimerTrackActivity()
                        }
                        if (settingsState.readerThemeDirty) {
                            settingsState.savedReaderTheme = themeCombo.currentIndex
                            AppSettings.readerPageTheme = themeCombo.currentIndex
                            AppSettings.saveReaderPageTheme()
                        }
                        if (settingsState.readerRsvpWpmDirty) {
                            settingsState.savedReaderRsvpWpm = rsvpWpmSpin.value
                            AppSettings.readerRsvpWpm = rsvpWpmSpin.value
                            AppSettings.saveReaderRsvpWpm()
                        }
                        if (settingsState.autoCacheModeDirty) {
                            settingsState.savedAutoCacheMode = autoCacheCombo.currentIndex
                            AppSettings.autoCacheMode = autoCacheCombo.currentIndex
                            AppSettings.saveAutoCacheMode()
                        }
                        if (settingsState.autoCleanupModeDirty) {
                            settingsState.savedAutoCleanupMode = autoCleanupCombo.currentIndex
                            AppSettings.autoCleanupMode = autoCleanupCombo.currentIndex
                            AppSettings.saveAutoCleanupMode()
                        }
                        if (settingsState.autoCleanupDelayDirty) {
                            settingsState.savedAutoCleanupDelay = autoCleanupDelaySpin.value
                            AppSettings.autoCleanupDelaySeconds = autoCleanupDelaySpin.value
                            AppSettings.saveAutoCleanupDelaySeconds()
                        }
                        if (settingsState.autoCleanupPeriodDirty) {
                            settingsState.savedAutoCleanupPeriod = autoCleanupPeriodCombo.currentIndex
                            AppSettings.autoCleanupUnusedPeriod = autoCleanupPeriodCombo.currentIndex
                            AppSettings.saveAutoCleanupUnusedPeriod()
                        }
                    }
                }

                Controls.Button {
                    text: qsTr("Reset")
                    onClicked: {
                        intervalSpin.value = 60
                        AppSettings.resetSyncInterval()
                        settingsState.saved = 60
                        progressIntervalSpin.value = 30
                        AppSettings.resetProgressInterval()
                        settingsState.savedProgress = 30
                        playerLockCheck.checked = false
                        AppSettings.resetPlayerLocked()
                        settingsState.savedPlayerLock = false
                        seekStepSpin.value = 10
                        AppSettings.resetSeekStepSeconds()
                        settingsState.savedSeekStep = 10
                        sleepTimerCheck.checked = false
                        AppSettings.resetSleepTimerEnabled()
                        settingsState.savedSleepTimerEnabled = false
                        sleepTimerSpin.value = 30
                        AppSettings.resetSleepTimerMinutes()
                        settingsState.savedSleepTimerMinutes = 30
                        sleepTimerTrackCheck.checked = true
                        AppSettings.resetSleepTimerTrackActivity()
                        settingsState.savedSleepTimerTrackActivity = true
                        themeCombo.currentIndex = 0
                        AppSettings.resetReaderPageTheme()
                        settingsState.savedReaderTheme = 0
                        rsvpWpmSpin.value = 250
                        AppSettings.resetReaderRsvpWpm()
                        settingsState.savedReaderRsvpWpm = 250
                        autoCacheCombo.currentIndex = 1
                        AppSettings.resetAutoCacheMode()
                        settingsState.savedAutoCacheMode = 1
                        autoCleanupCombo.currentIndex = 0
                        AppSettings.resetAutoCleanupMode()
                        settingsState.savedAutoCleanupMode = 0
                        autoCleanupDelaySpin.value = 10
                        AppSettings.resetAutoCleanupDelaySeconds()
                        settingsState.savedAutoCleanupDelay = 10
                        autoCleanupPeriodCombo.currentIndex = 0
                        AppSettings.resetAutoCleanupUnusedPeriod()
                        settingsState.savedAutoCleanupPeriod = 0
                    }
                }
            }

            Item { height: Kirigami.Units.smallSpacing; width: parent.width }

            Kirigami.Separator { Layout.fillWidth: true }

            Kirigami.Heading {
                text: qsTr("Account")
                level: 3
                leftPadding: Kirigami.Units.largeSpacing
                topPadding: Kirigami.Units.largeSpacing
                bottomPadding: 0
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: Kirigami.Units.largeSpacing
                Layout.rightMargin: Kirigami.Units.largeSpacing
                spacing: Kirigami.Units.smallSpacing

                Controls.Button {
                    icon.name: "system-log-out"
                    text: qsTr("Logout")
                    Layout.fillWidth: true
                    onClicked: {
                        drawer.close()
                        Api.stopAutoSync()
                        Api.clearPersistedCredentials()
                        Api.logout()
                        pageStack.clear()
                        pageStack.push(Qt.resolvedUrl("pages/LoginPage.qml"))
                    }
                }
            }

            Item { height: Kirigami.Units.smallSpacing; width: parent.width }

            Kirigami.Separator { Layout.fillWidth: true }

            RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: Kirigami.Units.largeSpacing
                Layout.rightMargin: Kirigami.Units.largeSpacing
                spacing: Kirigami.Units.smallSpacing

                Controls.Button {
                    icon.name: "help-about"
                    text: qsTr("About")
                    Layout.fillWidth: true
                    onClicked: {
                        drawer.close()
                        pageStack.push(Qt.resolvedUrl("pages/AboutPage.qml"))
                    }
                }
            }
        }
    }

    Component.onCompleted: {
        Api.playerEngine = playerItem
        Api.restoreCredentials()
    }

    footer: (Api.loggedIn || Api.offlineMode) && (root.player.bookDuration > 0 || Api.downloadQueueActive)
        ? downloadFooter : null

    readonly property QtObject downloadFooter: ColumnLayout {
        spacing: 0
        PlayerBar {
            player: root.player
            playerLocked: AppSettings.playerLocked
            visible: root.player.bookDuration > 0
            Layout.fillWidth: true
        }
        DownloadQueueBar {
            api: Api
            visible: Api.downloadQueueActive
            Layout.fillWidth: true
        }
    }

    Connections {
        target: Api
        function onLoginSuccess(token) {
            Api.persistCredentials()
            Api.startAutoSync()
            pageStack.clear()
            pageStack.push(Qt.resolvedUrl("pages/HomePage.qml"))
        }
        function onAuthorizeSuccess() {
            Api.startAutoSync()
            pageStack.clear()
            pageStack.push(Qt.resolvedUrl("pages/HomePage.qml"))
        }
        function onAuthorizeError(msg) {
            if (Api.offlineMode) {
                if (!pageStack.currentItem || pageStack.currentItem.isLoginPage)
                    pageStack.push(Qt.resolvedUrl("pages/HomePage.qml"))
                return
            }
            const current = pageStack.currentItem
            if (current && current.isLoginPage) {
                current.finishAutoLogin(msg)
            } else {
                pageStack.clear()
                pageStack.push(Qt.resolvedUrl("pages/LoginPage.qml"), { errorMessage: msg })
            }
        }
        function onTokenRefreshed() {
            Api.authorize()
        }
        function onCredentialsRestored() {
            if (Api.loggedIn)
                Api.authorizeStartup()
        }
    }

    AudioEngine {
        id: playerItem
    }

    SslErrorDialog {
        id: sslDialog
    }

    Connections {
        target: Api
        function onSslErrorRequested(decisionId, hostname, errorMessage) {
            sslDialog.decisionId = decisionId
            sslDialog.serverHostname = hostname
            sslDialog.errorMessage = errorMessage
            sslDialog.open()
        }
    }

    MouseArea {
        anchors.fill: parent
        z: -1
        propagateComposedEvents: true
        onPressed: playerItem.resetActivityTimer()
        onPositionChanged: playerItem.resetActivityTimer()
        onWheel: playerItem.resetActivityTimer()
    }
}
