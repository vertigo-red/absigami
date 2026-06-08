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
    property alias error: player.error
    property alias errorString: player.errorString

    property string currentTitle: ""
    property string currentTrackName: ""
    property string currentAuthor: ""
    property string currentArtUrl: ""
    property int currentTrackIndex: 0
    property double bookDuration: 0
    property double bookPosition: 0
    property var trackDurations: []

    signal playbackStateChanged()

    function play() { player.play() }
    function pause() { player.pause() }
    function stop() { player.stop() }
    function seek(pos) { player.position = pos }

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
            root.playbackStateChanged()
            root.updateMprisMetadata()
        }
        onPlaybackStateChanged: {
            root.playbackStateChanged()
            root.updateMprisMetadata()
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

    Connections {
        target: Mpris
        function onPlayRequested() { player.play() }
        function onPauseRequested() { player.pause() }
        function onPlayPauseRequested() { player.playing ? player.pause() : player.play() }
        function onStopRequested() { player.stop() }
        function onNextRequested() {}
        function onPreviousRequested() {}
        function onSeekRequested(offsetUs) {
            player.position = Math.max(0, Math.min(player.duration, player.position + offsetUs / 1000))
        }
    }
}
