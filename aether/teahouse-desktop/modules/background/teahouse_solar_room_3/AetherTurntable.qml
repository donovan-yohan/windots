import QtQuick
import qs.services

// Host this in the real desktop/background item, not a top-level Overlay window.
// paintedFrame is the actual source-to-screen image rectangle (including any crop offset).
Turntable {
    id: deck
    required property string targetScreenName
    required property string hostScreenName
    required property url presentedPlate
    required property rect paintedFrame
    readonly property var expectedPlates: ["Dawn.png","Day.png","Sunset.png","Night.png"].map(name => String(Qt.resolvedUrl(name)))
    readonly property var crop: registration.crop
    visible: targetScreenName.length > 0 && hostScreenName === targetScreenName
        && expectedPlates.includes(String(presentedPlate))
        && paintedFrame.width > 0 && paintedFrame.height > 0
    x: paintedFrame.x + crop[0] / registration.frame[0] * paintedFrame.width
    y: paintedFrame.y + crop[1] / registration.frame[1] * paintedFrame.height
    width: crop[2] / registration.frame[0] * paintedFrame.width
    height: crop[3] / registration.frame[1] * paintedFrame.height

    playerOwner: Players.active ?? null
    volumeOwner: Audio.sink ?? null
    cover: visible ? (playerOwner?.trackArtUrl ?? "") : ""
    playing: !!playerOwner?.isPlaying
    trackProgress: mediaTimeline.progress
    needleProgress: mediaTimeline.needleProgress
    readoutTitle: playerOwner?.trackTitle ?? ""
    readoutArtist: playerOwner?.trackArtist ?? ""
    readoutElapsed: mediaTimeline.elapsedSeconds
    readoutDuration: mediaTimeline.durationSeconds
    MediaProgress {
        id: mediaTimeline
        player: deck.playerOwner
        sampling: deck.visible && deck.enabled
    }
    volume: Audio.volume
    canToggle: !!playerOwner?.canTogglePlaying
    canNext: !!playerOwner?.canGoNext
    canPrevious: !!playerOwner?.canGoPrevious
    canStop: !!playerOwner?.canControl
    canSetVolume: !!volumeOwner?.ready && !!volumeOwner?.audio
    canSeek: !!playerOwner?.canSeek && !!playerOwner?.positionSupported && !!playerOwner?.lengthSupported
    seekTrack: playerOwner?.uniqueId ?? null
    seekDuration: playerOwner?.lengthSupported ? playerOwner.length : 0

    onToggleRequested: owner => {
        if (visible && owner && owner === Players.active && owner.canTogglePlaying) owner.togglePlaying()
    }
    onNextRequested: owner => {
        if (visible && owner && owner === Players.active && owner.canGoNext) owner.next()
    }
    onPreviousRequested: owner => {
        if (visible && owner && owner === Players.active && owner.canGoPrevious) owner.previous()
    }
    onStopRequested: owner => {
        if (visible && owner && owner === Players.active && owner.canControl) owner.stop()
    }
    onVolumeRequested: (owner, value) => {
        if (visible && owner && owner === Audio.sink && owner.ready && owner.audio) Audio.setVolume(value)
    }
    onSeekRequested: (owner, track, duration, fraction) => {
        if (visible && owner === Players.active) mediaTimeline.seekTo(owner, track, duration, fraction)
    }
}
