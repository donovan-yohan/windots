pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Io

Image {
    id: room
    asynchronous: true
    fillMode: Image.PreserveAspectCrop
    source: Qt.resolvedUrl("ForestHouseSpiralStair.png")
    visible: status === Image.Ready

    IpcHandler {
        target: "samsungReadingRoom"

        function status(): string {
            return JSON.stringify({ ready: room.visible, source: String(room.source),
                image: [room.sourceSize.width, room.sourceSize.height],
                viewport: [room.width, room.height], painted: [room.paintedWidth, room.paintedHeight] });
        }

        function capture(): string {
            if (!room.visible) return "not ready";
            const path = Qt.resolvedUrl("applied.png").toString().replace(/^file:\/\/\//, "");
            return room.grabToImage(result => console.info("[samsung-spiral-stair] capture", result.saveToFile(path)),
                Qt.size(room.width, room.height)) ? "queued" : "refused";
        }
    }
}
