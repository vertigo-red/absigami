import QtQuick
import QtMultimedia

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
    }

    MediaPlayer {
        id: player
        audioOutput: AudioOutput {}

        onPlayingChanged: root.playbackStateChanged()
        onPlaybackStateChanged: root.playbackStateChanged()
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
        }
    }
}
