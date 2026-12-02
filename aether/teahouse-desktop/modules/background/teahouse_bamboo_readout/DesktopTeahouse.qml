pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Io

Item {
    id: root
    required property string attachedScreen
    readonly property bool ready: picture.status === Image.Ready && qualified
    readonly property url plateUrl: Qt.resolvedUrl("base.png")
    property bool qualified: false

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

        Image {
            id: picture
            anchors.fill: parent
            source: root.plateUrl
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            visible: root.ready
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
        running: !root.qualified && picture.status === Image.Ready && deck.visible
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
