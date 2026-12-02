pragma ComponentBehavior: Bound
import QtQuick

// Only the accepted image and (while decoding or fading) its successor are resident here.
Item {
    id: room
    property int requested: 1
    property int duration: 1600
    property bool animate: true
    property vector3d shaftWeights: Qt.vector3d(0, 0, 0)
    readonly property bool ready: front.status === Image.Ready
    readonly property bool fading: fade.running
    readonly property int current: accepted
    readonly property bool failed: incoming.status === Image.Error
    readonly property real progress: incoming.opacity
    readonly property var plates: ["Dawn.png", "Day.png", "Sunset.png", "Night.png"]
    property int accepted: -1
    property int pending: -1
    property bool initialized: false
    property bool secondIsFront: false
    readonly property Image front: secondIsFront ? second : first
    readonly property Image incoming: secondIsFront ? first : second
    property real blend: 0

    function slotAt(minute) {
        const m = ((minute % 1440) + 1440) % 1440
        return m < 330 ? 3 : m < 480 ? 0 : m < 990 ? 1 : m < 1170 ? 2 : 3
    }

    // Soft noon leakage, a sweep between the sunset keys, none at dawn or night.
    function shaftsAt(minute) {
        const m = ((minute % 1440) + 1440) % 1440
        const slot = slotAt(m)
        if (slot === 1) return Qt.vector3d(.10, 0, 0)
        if (slot !== 2) return Qt.vector3d(0, 0, 0)
        const t = (m - 990) / 180
        const q = Math.min(1, Math.max(0, t * 2))
        const r = Math.min(1, Math.max(0, t * 2 - 1))
        const intensity = Math.min(1, .33 + 4*t, 7*(1-t))
        return Qt.vector3d((1-q)*intensity, (q-r)*intensity, r*intensity)
    }

    function request() {
        if (!initialized || fading) return
        if (requested === accepted || requested < 0 || requested >= plates.length) {
            pending = -1
            incoming.source = ""
            return
        }
        pending = requested
        incoming.source = Qt.resolvedUrl(plates[pending])
        startIfReady()
    }
    function startIfReady() {
        if (pending !== requested || pending < 0 || fading || incoming.status !== Image.Ready) return
        if (!animate || !ready || duration <= 0) commit()
        else fade.start()
    }
    function commit() {
        // Transfer the actual decoded item, not just its URL; don't decode or upload it twice.
        accepted = pending
        pending = -1
        secondIsFront = !secondIsFront
        blend = 0
        incoming.source = ""
        Qt.callLater(request)
    }

    onRequestedChanged: request()
    Component.onCompleted: {
        accepted = requested >= 0 && requested < plates.length ? requested : 1
        first.source = Qt.resolvedUrl(plates[accepted])
        initialized = true
    }
    component Plate: Image {
        id: plate
        anchors.fill: parent
        z: room.front === plate ? 0 : 1
        opacity: room.front === plate ? 1 : room.blend
        visible: opacity > 0
        cache: false
        onStatusChanged: room.startIfReady()
    }
    Plate { id: first; asynchronous: room.initialized }
    Plate { id: second; asynchronous: true }
    NumberAnimation {
        id: fade
        target: room
        property: "blend"
        from: 0; to: 1
        duration: room.duration
        easing.type: Easing.InOutSine
        onFinished: room.commit()
    }
    Image { id: keys; visible: false; source: "ShaftKeys.png"; smooth: true }
    ShaderEffect {
        anchors.fill: parent
        z: 2
        visible: room.ready && (weights.x + weights.y + weights.z) > 0
        readonly property var field: keys
        readonly property vector3d weights: room.shaftWeights
        fragmentShader: "shafts.frag.qsb"
    }
}
