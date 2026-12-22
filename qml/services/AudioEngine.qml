import QtQuick
import QtMultimedia

Item {
    id: root

    property alias source: player.source
    property alias playing: player.playing
    property alias position: player.position
    property alias duration: player.duration
    property alias seekable: player.seekable

    property string currentTitle: ""
    property string currentTrackName: ""
    property string currentAuthor: ""
    property string currentArtUrl: ""
    property string currentBookId: ""
    property int currentTrackIndex: 0
    property double bookDuration: 0
    property double bookPosition: 0
    property var trackDurations: []

    property bool sleepTimerEnabled: AppSettings.sleepTimerEnabled
    property int sleepTimerMinutes: AppSettings.sleepTimerMinutes
    property bool sleepTimerTrackActivity: AppSettings.sleepTimerTrackActivity
    property double sleepTimerRemaining: 0
    property bool _pausedByIdle: false

    property double _pendingSwitchPos: -1
    property int _pendingSwitchTrack: -1
    property bool _pendingSwitchResume: false
    property int _pendingSwitchAttempts: 0

    Component.onCompleted: IdleDetector.trackActivity = sleepTimerTrackActivity

    function _updateIdleDetector() {
        if (player.playing && sleepTimerEnabled && sleepTimerMinutes > 0) {
            IdleDetector.setTimeout(sleepTimerMinutes * 60 * 1000)
        } else {
            IdleDetector.clearTimeout()
        }
    }

    function getIdleMs() {
        var ms = IdleDetector.systemIdleTimeMs
        return ms >= 0 ? ms : 0
    }

    function resetActivityTimer() {
        _pausedByIdle = false
        pauseStopTimer.stop()
        if (IdleDetector.trackActivity)
            IdleDetector.resetIdleTimer()
    }

    function play() {
        if (currentBookId && !Api.hasActiveSession())
            Api.startSession(currentBookId)
        resetActivityTimer()
        player.play()
    }
    function pause() {
        syncProgress()
        Api.syncSession(bookPosition / 1000, bookDuration / 1000)
        player.pause()
    }
    function stopPlayback() {
        if (currentBookId && bookDuration > 0) {
            Api.updateProgress(currentBookId, bookPosition / 1000, bookDuration / 1000, -1)
            Api.syncSession(bookPosition / 1000, bookDuration / 1000)
        }
        Api.closeSession()
        _cancelPendingSwitch()
        player.stop()
        player.source = ""
        currentBookId = ""
        currentTitle = ""
        currentTrackName = ""
        currentAuthor = ""
        currentArtUrl = ""
        currentTrackIndex = 0
        bookDuration = 0
        bookPosition = 0
        trackDurations = []
        if (Qt.platform.os !== "android") {
            Mpris.setPlaybackStatus("Stopped")
            Mpris.setTitle("")
            Mpris.setAlbum("")
            Mpris.setArtist("")
            Mpris.setDuration(0)
            Mpris.setPosition(0)
        }
    }
    function seek(pos) {
        resetActivityTimer()
        player.position = pos
    }

    function syncProgress() {
        if (currentBookId && bookDuration > 0)
            Api.updateProgress(currentBookId, bookPosition / 1000, bookDuration / 1000, -1)
    }

    function switchToLocalIfAvailable() {
        if (!currentBookId) return
        if (_pendingSwitchPos >= 0) return
        var src = String(player.source)
        if (src.indexOf("file:") === 0) return
        var local = Api.localTrackUrl(currentBookId, currentTrackIndex)
        if (!local) return
        _pendingSwitchPos = player.position
        _pendingSwitchTrack = currentTrackIndex
        _pendingSwitchResume = player.playing
        _pendingSwitchAttempts = 0
        player.source = local
        if (_pendingSwitchResume) player.play()
        localSwitchTimer.start()
    }

    function _cancelPendingSwitch() {
        _pendingSwitchPos = -1
        _pendingSwitchTrack = -1
        _pendingSwitchResume = false
        _pendingSwitchAttempts = 0
        localSwitchTimer.stop()
    }

    function setBookInfo(title, trackIndex, durations) {
        _cancelPendingSwitch()
        currentTitle = title
        currentTrackIndex = trackIndex
        trackDurations = durations
        var total = 0
        for (var i = 0; i < durations.length; ++i)
            total += durations[i]
        bookDuration = total

        if (currentBookId && AppSettings.autoCacheAudioEnabled()
                && Api.itemCacheProgress(currentBookId) < 1.0)
            Api.cacheItem(currentBookId, durations.length)

        if (Qt.platform.os !== "android") {
            Mpris.setTitle(title)
            Mpris.setAlbum(title)
            Mpris.setArtist(root.currentAuthor)
            Mpris.setArtUrl(root.currentArtUrl)
            Mpris.setDuration(total)
        }
    }

    function updateMprisMetadata() {
        var status = "Stopped"
        if (player.playbackState === MediaPlayer.PlayingState)
            status = "Playing"
        else if (player.playbackState === MediaPlayer.PausedState)
            status = "Paused"
        if (Qt.platform.os !== "android") {
            Mpris.setPlaybackStatus(status)
            Mpris.setPosition(bookPosition)
            Mpris.setCanSeek(player.seekable)
            Mpris.setCanPause(player.playbackState === MediaPlayer.PlayingState)
            Mpris.setCanPlay(player.playbackState !== MediaPlayer.PlayingState)
        }
    }

    MediaPlayer {
        id: player
        audioOutput: AudioOutput {}

        onPlayingChanged: {
            root.updateMprisMetadata()
            root._updateIdleDetector()
            if (!player.playing && root._pausedByIdle) {
                pauseStopTimer.restart()
            }
        }
        onPlaybackStateChanged: {
            root.updateMprisMetadata()
        }
        onMediaStatusChanged: {
            if (mediaStatus === MediaPlayer.EndOfMedia) {
                if (root.currentBookId && root.bookDuration > 0) {
                    Api.updateProgress(root.currentBookId, root.bookDuration / 1000, root.bookDuration / 1000, 1)
                    Api.syncSession(root.bookPosition / 1000, root.bookDuration / 1000)
                }
                Api.closeSession()
            }
        }
    }

    Timer {
        interval: 1000
        repeat: true
        running: player.playing && root.bookDuration > 0
        onTriggered: {
            if (root._pendingSwitchPos >= 0) return
            var cum = 0
            for (var i = 0; i < root.currentTrackIndex; ++i)
                cum += (root.trackDurations[i] || 0)
            root.bookPosition = cum + player.position
            root.updateMprisMetadata()
            if (root.sleepTimerEnabled && root.sleepTimerMinutes > 0)
                root.sleepTimerRemaining = Math.max(0, root.sleepTimerMinutes * 60 * 1000 - root.getIdleMs())
            else
                root.sleepTimerRemaining = 0
        }
    }

    Timer {
        id: sessionSyncTimer
        interval: Math.max(5000, AppSettings.progressInterval * 1000)
        repeat: true
        running: player.playing && root.currentBookId !== ""
        onTriggered: {
            if (root.currentBookId && root.bookDuration > 0)
                Api.syncSession(root.bookPosition / 1000, root.bookDuration / 1000)
        }
    }

    Connections {
        target: AppSettings
        function onProgressIntervalChanged() {
            sessionSyncTimer.interval = Math.max(5000, AppSettings.progressInterval * 1000)
        }
        function onSleepTimerTrackActivityChanged() {
            root.sleepTimerTrackActivity = AppSettings.sleepTimerTrackActivity
            IdleDetector.trackActivity = root.sleepTimerTrackActivity
            root._updateIdleDetector()
        }
    }

    Timer {
        id: pauseStopTimer
        interval: 60000
        repeat: false
        running: false
        onTriggered: {
            root.stopPlayback()
        }
    }

    Timer {
        id: localSwitchTimer
        interval: 100
        repeat: true
        running: false
        onTriggered: {
            if (root._pendingSwitchPos < 0) {
                stop()
                return
            }
            if (root._pendingSwitchTrack !== root.currentTrackIndex) {
                root._cancelPendingSwitch()
                return
            }
            if (player.position >= root._pendingSwitchPos - 500) {
                stop()
                root._pendingSwitchPos = -1
                root._pendingSwitchTrack = -1
                root._pendingSwitchResume = false
                root._pendingSwitchAttempts = 0
                return
            }
            if (++root._pendingSwitchAttempts > 100) {
                root._cancelPendingSwitch()
                return
            }
            if (!player.seekable) return
            root.seek(root._pendingSwitchPos)
        }
    }

    Connections {
        target: Api
        function onMediaCacheTrackCached(itemId, trackIndex) {
            if (root.currentBookId === itemId && trackIndex === root.currentTrackIndex)
                root.switchToLocalIfAvailable()
        }
    }

    Connections {
        target: Qt.platform.os === "android" ? null : Mpris
        function onPlayRequested() { root.resetActivityTimer(); player.play() }
        function onPauseRequested() { root.resetActivityTimer(); player.pause() }
        function onPlayPauseRequested() { root.resetActivityTimer(); player.playing ? player.pause() : player.play() }
        function onStopRequested() { root.resetActivityTimer(); root.stopPlayback() }
        function onNextRequested() {
            root.resetActivityTimer()
            player.position = Math.min(player.duration, player.position + AppSettings.seekStepSeconds * 1000)
        }
        function onPreviousRequested() {
            root.resetActivityTimer()
            player.position = Math.max(0, player.position - AppSettings.seekStepSeconds * 1000)
        }
        function onSeekRequested(offsetUs) {
            root.resetActivityTimer()
            player.position = Math.max(0, Math.min(player.duration, player.position + offsetUs / 1000))
        }
    }

    Connections {
        target: IdleDetector
        function onTimeoutReached() {
            root._pausedByIdle = true
            root.pause()
        }
        function onResumingFromIdle() {
            root.resetActivityTimer()
        }
    }
}
