import QtQuick
import QtQuick.Window
import "Scene.js" as Scene

Window {
    id: window
    width: 1280
    height: 720
    flags: Qt.Tool | Qt.WindowTitleHint | Qt.WindowCloseButtonHint
    visible: true
    color: "#28221d"
    title: "Mountain Teahouse — local turntable preview"

    property int track: 0
    property int toggles: 0
    property int skips: 0
    property int rewinds: 0
    property int stops: 0
    property int volumeChanges: 0
    property int seeks: 0
    property bool playing: false
    property real volume: 0.7125
    property var timelineOwner: timelinePlayer

    property alias elapsed: timelinePlayer.position
    property alias duration: timelinePlayer.length
    property alias hasDuration: timelinePlayer.lengthSupported
    property alias seekAllowed: timelinePlayer.canSeek
    property alias trackIdentity: timelinePlayer.uniqueId

    property alias needleProgress: progress.progress
    property var activeOwner: firstPlayer
    property var audioOwner: audio
    property bool showPlate: true
    property url alternateCover
    property string demoTitle: "Morning in the Valley"
    property string demoArtist: "Rainlight Quartet"
    QtObject { id: firstPlayer }
    QtObject { id: audio }
    QtObject { id: secondAudio }
    QtObject { id: secondPlayer }
    QtObject {
        id: timelinePlayer
        property bool positionSupported: true
        property bool lengthSupported: true
        property bool canSeek: true
        property real position: 0
        property real length: 180
        property bool isPlaying: false
        property int uniqueId: 0
    }
    MediaProgress {
        id: progress
        player: window.timelineOwner
    }
    function replacePlayer() { activeOwner = secondPlayer }
    function replaceAudio() { audioOwner = secondAudio }

    Item {
        id: frame
        objectName: "canvas"
        width: Math.min(window.width, window.height * 16 / 9)
        height: width * 9 / 16
        anchors.centerIn: parent
        Image { anchors.fill: parent; source: "base.png"; visible: window.showPlate }
        Turntable {
            id: table
            objectName: "turntable"
            readonly property var crop: Scene.data.crop
            x: frame.width * crop[0] / 1600
            y: frame.height * crop[1] / 900
            width: frame.width * crop[2] / 1600
            height: frame.height * crop[3] / 900
            playing: window.playing
            trackProgress: progress.progress
            needleProgress: progress.needleProgress
            readoutTitle: window.timelineOwner ? window.demoTitle : ""
            readoutArtist: window.timelineOwner ? window.demoArtist : ""
            readoutElapsed: progress.elapsedSeconds
            readoutDuration: progress.durationSeconds
            volume: window.volume
            cover: String(window.alternateCover).length ? window.alternateCover
                   : Qt.resolvedUrl(window.track === 0 ? "cover-garden.svg" : "cover-night.svg")
            playerOwner: window.activeOwner
            volumeOwner: window.audioOwner
            canToggle: true
            canNext: true
            canPrevious: true
            canStop: true
            canSetVolume: true
            canSeek: !!window.timelineOwner?.canSeek && !!window.timelineOwner?.positionSupported && !!window.timelineOwner?.lengthSupported
            seekTrack: window.timelineOwner?.uniqueId ?? null
            seekDuration: window.timelineOwner?.length ?? 0
            onToggleRequested: owner => {
                if (owner !== window.activeOwner) return
                ++window.toggles
                window.playing = !window.playing
            }
            onNextRequested: owner => {
                if (owner !== window.activeOwner) return
                ++window.skips
                window.track = 1 - window.track
            }
            onPreviousRequested: owner => {
                if (owner !== window.activeOwner) return
                ++window.rewinds
                window.track = 1 - window.track
            }
            onStopRequested: owner => {
                if (owner !== window.activeOwner) return
                ++window.stops
                window.playing = false
            }
            onVolumeRequested: (owner, value) => {
                if (owner !== window.audioOwner) return
                ++window.volumeChanges
                window.volume = value
            }
            onSeekRequested: (owner, track, duration, fraction) => {
                if (owner === window.activeOwner && progress.seekTo(window.timelineOwner, track, duration, fraction))
                    ++window.seeks
            }
        }
    }
}
