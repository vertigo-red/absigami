import QtQuick
import QtMultimedia
import abs 1.0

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

    function play() {
        if (currentBookId && !Api.hasActiveSession())
            Api.startSession(currentBookId)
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
        Mpris.setPlaybackStatus("Stopped")
        Mpris.setTitle("")
        Mpris.setAlbum("")
        Mpris.setArtist("")
        Mpris.setDuration(0)
        Mpris.setPosition(0)
    }
    function seek(pos) { player.position = pos }

    function syncProgress() {
        if (currentBookId && bookDuration > 0)
            Api.updateProgress(currentBookId, bookPosition / 1000, bookDuration / 1000, -1)
    }

    function setBookInfo(title, trackIndex, durations) {
        currentTitle = title
        currentTrackIndex = trackIndex
        trackDurations = durations
        var total = 0
        for (var i = 0; i < durations.length; ++i)
            total += durations[i]
        bookDuration = total

        Mpris.setTitle(title)
        Mpris.setAlbum(title)
        Mpris.setArtist(root.currentAuthor)
        Mpris.setArtUrl(root.currentArtUrl)
        Mpris.setDuration(total)
    }

    function updateMprisMetadata() {
        var status = "Stopped"
        if (player.playbackState === MediaPlayer.PlayingState)
            status = "Playing"
        else if (player.playbackState === MediaPlayer.PausedState)
            status = "Paused"
        Mpris.setPlaybackStatus(status)
        Mpris.setPosition(bookPosition)
        Mpris.setCanSeek(player.seekable)
        Mpris.setCanPause(player.playbackState === MediaPlayer.PlayingState)
        Mpris.setCanPlay(player.playbackState !== MediaPlayer.PlayingState)
    }

    MediaPlayer {
        id: player
        audioOutput: AudioOutput {}

        onPlayingChanged: {
            root.updateMprisMetadata()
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
            var cum = 0
            for (var i = 0; i < root.currentTrackIndex; ++i)
                cum += (root.trackDurations[i] || 0)
            root.bookPosition = cum + player.position
            root.updateMprisMetadata()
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
    }

    Connections {
        target: Mpris
        function onPlayRequested() { player.play() }
        function onPauseRequested() { player.pause() }
        function onPlayPauseRequested() { player.playing ? player.pause() : player.play() }
        function onStopRequested() { root.stopPlayback() }
        function onSeekRequested(offsetUs) {
            player.position = Math.max(0, Math.min(player.duration, player.position + offsetUs / 1000))
        }
    }
}
