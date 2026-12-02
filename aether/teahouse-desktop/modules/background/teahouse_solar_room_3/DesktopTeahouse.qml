pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Io
import "../teahouse_solar_clock_3" as Shared

Item {
    id: root
    required property string attachedScreen
    readonly property bool ready: picture.ready && qualified
    readonly property url plateUrl: Qt.resolvedUrl("base.png")
    property bool qualified: false
    readonly property bool roomSun: Shared.TeahouseSkyClock.overrideSlot === 2
        || (Shared.TeahouseSkyClock.fresh && [0,1].includes(Shared.TeahouseSkyClock.weather.weatherCode))

    function controlPicks(): list<string> {
        return deck.controlKeys.map(key => {
            const p = deck.localPoint(deck.registration.points[key]);
            return deck.hit(p.x, p.y);
        });
    }

    Item {
        id: sample
        anchors.fill: parent
        visible: true

        TeahouseLightCycle {
            id: picture
            anchors.fill: parent
            visible: root.ready
            requested: Shared.TeahouseSkyClock.slot
            duration: 2100
            readonly property real paintedWidth: width
            readonly property real paintedHeight: height
            readonly property url source: front.source
            readonly property real sun: (current === 2 ? 1-blend : 0) + (pending === 2 ? blend : 0)
            readonly property real lamp: (current === 3 ? 1-blend : 0) + (pending === 3 ? blend : 0)
            shaftWeights: root.roomSun ? Qt.vector3d(sun*.24,0,0) : Qt.vector3d(0,0,0)
        }
        TeahouseRoomAir {
            anchors.fill: picture
            visible: root.ready
            sun: root.roomSun ? picture.sun : 0
            lamp: picture.lamp
        }

        AetherShelfAlarmClock {
            id: shelfClock
            visible: root.ready
            x: (picture.width - picture.paintedWidth) / 2
            y: (picture.height - picture.paintedHeight) / 2
            width: picture.paintedWidth
            height: picture.paintedHeight
        }

        AetherTurntable {
            id: deck
            opacity: root.ready ? 1 : 0.001
            enabled: root.ready
            targetScreenName: "Artist 24 Pro"
            hostScreenName: root.attachedScreen
            presentedPlate: picture.source
            paintedFrame: Qt.rect((picture.width - picture.paintedWidth) / 2,
                                  (picture.height - picture.paintedHeight) / 2,
                                  picture.paintedWidth, picture.paintedHeight)
        }
    }

    Timer {
        running: !root.qualified && picture.ready && deck.visible
        interval: 250
        repeat: true
        onTriggered: {
            root.qualified = root.controlPicks().join(",") === deck.controlKeys.join(",")
            if (root.qualified) console.info("[teahouse] XP-Pen wall and mesh ready")
        }
    }

    IpcHandler {
        target: "teahouse"
        function status(): string {
            return JSON.stringify({ screen: root.attachedScreen, ready: root.ready,
                full: [root.width, root.height], canvas: [deck.paintedFrame.width, deck.paintedFrame.height],
                widget: [deck.x, deck.y, deck.width, deck.height], picks: root.controlPicks(), model: deck.registration.product || "Vintage",
                phase: picture.current, requestedPhase: picture.requested, fading: picture.fading, dustSun: root.roomSun ? picture.sun : 0, dustLamp: picture.lamp,
                player: deck.playerOwner !== null, cover: String(deck.cover).length > 0,
                playing: deck.playing, transport: deck.canToggle, fader: deck.canSetVolume,
                progress: deck.trackProgress, seekable: deck.seekEnabled, stylusAngle: deck.stylusAngle,
                stylusRadius: deck.stylusRadius() });
        }
        function capture(): string {
            if (!root.ready) return "not ready";
            const dest = Qt.resolvedUrl("capture.png").toString().replace(/^file:\/\/\//, "");
            return sample.grabToImage(image => console.info("[teahouse] capture " + image.saveToFile(dest)),
                                      Qt.size(1600, 900)) ? "queued" : "capture refused";
        }
    }
}
