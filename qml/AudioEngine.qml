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

    signal playbackStateChanged()

    function play() { player.play() }
    function pause() { player.pause() }
    function stop() { player.stop() }
    function seek(pos) { player.position = pos }

    MediaPlayer {
        id: player
        audioOutput: AudioOutput {}

        onPlayingChanged: root.playbackStateChanged()
        onPlaybackStateChanged: root.playbackStateChanged()
    }
}
