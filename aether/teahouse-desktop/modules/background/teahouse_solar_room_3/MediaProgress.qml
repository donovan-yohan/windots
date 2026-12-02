pragma ComponentBehavior: Bound

import QtQuick

// Windows exposes a projected position getter: read it, do not run another clock.
Item {
    id: timeline
    property var player: null
    property bool sampling: true
    readonly property real progress: state.progress
    readonly property real needleProgress: state.pending?.fraction ?? progress
    readonly property int elapsedSeconds: state.elapsedSeconds
    readonly property int durationSeconds: state.durationSeconds

    function seekTo(owner, track, duration, fraction): bool {
        if (!sampling || !owner || owner !== player || track == null || owner.uniqueId !== track || !owner.canSeek
            || !owner.positionSupported || !owner.lengthSupported || owner.length !== duration
            || !Number.isFinite(duration) || duration <= 0
            || !Number.isFinite(fraction) || fraction < 0 || fraction > 1) return false
        const request = { owner, track, duration, fraction }
        state.pending = request
        seekDeadline.restart()
        try {
            owner.position = duration * fraction
        } catch (error) {
            if (state.pending === request) clearPending()
            return false
        }
        return true
    }

    QtObject {
        id: state
        property real progress: -1
        property int elapsedSeconds: -1
        property int durationSeconds: -1
        property var pending: null
    }

    function clearPending(): void {
        seekDeadline.stop()
        state.pending = null
    }

    function sample(positionEvent = false): void {
        const owner = player
        const available = sampling && owner?.positionSupported && owner?.lengthSupported
        const length = sampling && owner?.lengthSupported ? owner.length : 0
        const position = sampling && owner?.positionSupported ? owner.position : NaN
        const valid = Number.isFinite(length) && length > 0 && Number.isFinite(position)
        state.durationSeconds = Number.isFinite(length) && length > 0 ? Math.floor(length) : -1
        state.elapsedSeconds = Number.isFinite(position) && position >= 0
            ? Math.floor(state.durationSeconds >= 0 ? Math.min(position, length) : position) : -1
        state.progress = valid
            ? Math.max(0, Math.min(1, position / length)) : -1
        const request = state.pending
        if (!request) return
        if (!available || owner !== request.owner || owner.uniqueId !== request.track
            || length !== request.duration || !owner.canSeek) {
            clearPending()
        } else if (positionEvent && valid
                   && Math.abs(state.progress - request.fraction) <= Math.min(.75 / length, .01)) {
            // This API has no seek receipt. Only a provider position event near the target
            // can settle the preview; a projected clock tick is not confirmation.
            clearPending()
        }
    }

    onPlayerChanged: sample()
    onSamplingChanged: sample()
    Component.onCompleted: sample()

    Connections {
        target: timeline.player ?? null
        function onPositionChanged() { timeline.sample(true) }
        function onLengthChanged() { timeline.sample() }
        function onPositionSupportedChanged() { timeline.sample() }
        function onLengthSupportedChanged() { timeline.sample() }
        function onIsPlayingChanged() { timeline.sample() }
        function onUniqueIdChanged() { timeline.sample() }
        function onCanSeekChanged() { timeline.sample() }
    }

    Timer {
        id: seekDeadline
        interval: 2200
        onTriggered: {
            timeline.sample()
            timeline.clearPending()
        }
    }

    Timer {
        interval: 250
        repeat: true
        running: timeline.sampling && !!timeline.player?.isPlaying && !!timeline.player?.positionSupported
        onTriggered: timeline.sample()
    }
}
