pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls.Basic as Controls
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.services
import "Masonry.js" as Masonry

Flickable {
    id: board
    required property var entries
    required property bool opened
    required property bool reducedMotion
    required property bool armed
    required property real launchDistance
    required property int columns
    required property real cardWidth
    required property real gap
    readonly property real overscan: height / 3
    readonly property int count: entries.length
    readonly property int mountedCount: mounts.count
    readonly property int stagger: Math.round(Tokens.anim.durations.expressiveFastEffects / 9)
    readonly property var emptyRow: ({id: "", title: "", detail: "", group: "", keys: []})
    property var plan: ({lanes: [], byId: ({}), height: 0})
    property var paint: Object.create(null)
    property var heights: Object.create(null)
    property bool introPending: false
    property bool completed: false
    property bool repackPending: false

    objectName: "shortcut-board"
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    flickableDirection: Flickable.VerticalFlick
    contentWidth: width
    contentHeight: plan.height
    interactive: opened && contentHeight > height
    Controls.ScrollBar.vertical: StyledScrollBar {
        flickable: board
        policy: Controls.ScrollBar.AsNeeded
        anchors { top: board.top; bottom: board.bottom; left: board.right; leftMargin: Tokens.spacing.small }
        parent: board.parent
    }

    function resetScroll(): void {
        introPending = true;
        repackPending = true;
        cancelFlick();
        contentY = originY;
        Qt.callLater(repack);
    }

    function resetMetrics(): void {
        heights = Object.create(null);
        Qt.callLater(repack);
    }

    function repack(): void {
        if (!completed || width <= 0) return;
        const nextHeights = Object.create(null);
        plan = Masonry.pack(entries, columns, cardWidth, gap, row => {
            const signature = JSON.stringify([row.title, row.detail, row.keyDisplay ?? row.keys, row.group]);
            const old = heights[row.id];
            const result = old?.signature === signature ? old : {signature, height: ruler.measuredHeight(row)};
            nextHeights[row.id] = result;
            return result.height;
        });
        // Keep the other view's recent measurements across keystrokes; clear on metric changes.
        for (const id of Object.keys(nextHeights)) heights[id] = nextHeights[id];
        const limit = Math.max(originY, originY + contentHeight - height);
        if (contentY > limit) contentY = limit;
        repackPending = false;
        sync();
    }

    function sync(): void {
        if (!completed || repackPending || !armed || !opened || height <= 0) return;
        const top = contentY - originY;
        const next = Object.create(null);
        const window = Masonry.windowed(plan, top - overscan, top + height + overscan);
        for (const tile of window) {
            const prior = paint[tile.id];
            const intro = prior ? prior.intro : introPending && !reducedMotion
                && tile.y + tile.height > top && tile.y < top + height;
            next[tile.id] = {tile, intro, departing: false};
        }
        if (!reducedMotion) {
            for (const id of Object.keys(paint)) {
                if (next[id] || plan.byId[id]) continue;
                const prior = paint[id];
                if (prior.departing) {
                    if (retireTiles.running) next[id] = prior;
                } else if (prior.tile.y + prior.tile.height > top && prior.tile.y < top + height) {
                    next[id] = {tile: prior.tile, intro: false, departing: true};
                    if (!retireTiles.running) retireTiles.start();
                }
            }
        }
        introPending = false;
        for (let i = mounts.count - 1; i >= 0; --i) {
            if (!next[mounts.get(i).shortcutId]) mounts.remove(i);
        }
        const retained = Object.create(null);
        for (let i = 0; i < mounts.count; ++i) retained[mounts.get(i).shortcutId] = true;
        paint = next;
        for (const tile of window) {
            if (!retained[tile.id]) mounts.append({shortcutId: tile.id});
        }
    }

    onEntriesChanged: Qt.callLater(repack)
    onColumnsChanged: resetMetrics()
    onCardWidthChanged: resetMetrics()
    onGapChanged: resetMetrics()
    onContentYChanged: Qt.callLater(sync)
    onHeightChanged: Qt.callLater(sync)
    onReducedMotionChanged: Qt.callLater(sync)
    onArmedChanged: {
        if (armed) { introPending = true; Qt.callLater(repack); }
    }
    onOpenedChanged: {
        if (opened) { introPending = true; Qt.callLater(sync); }
    }
    Component.onCompleted: {
        completed = true;
        introPending = true;
        Qt.callLater(repack);
    }

    GuideCard {
        id: ruler
        objectName: "shortcut-ruler"
        entry: board.emptyRow
        visible: false
        exposed: false
        width: board.cardWidth
        onMetricsChanged: board.resetMetrics()
    }
    ListModel { id: mounts }
    Timer {
        id: retireTiles
        interval: Math.max(Tokens.anim.durations.expressiveFastEffects, Tokens.anim.durations.expressiveFastSpatial)
        onTriggered: board.sync()
    }

    Repeater {
        model: mounts
        delegate: Item {
            id: slot
            required property string shortcutId
            readonly property var record: board.paint[shortcutId]
            readonly property int rank: record?.tile.rank ?? 0
            readonly property int direction: rank % 2 === 0 ? -1 : 1
            readonly property bool exposed: board.opened && !record?.departing
            property bool landed: !record?.intro || board.reducedMotion

            objectName: "shortcut-card"
            x: record?.tile.x ?? 0
            y: record?.tile.y ?? 0
            width: record?.tile.width ?? 0
            height: record?.tile.height ?? 0
            z: exposed ? 1 : 0
            Component.onCompleted: { if (!landed) launch.start(); }

            Timer {
                id: launch
                interval: Math.min(9, slot.rank) * board.stagger
                onTriggered: slot.landed = true
            }
            GuideCard {
                id: face
                objectName: "shortcut-card-face"
                anchors.fill: parent
                entry: slot.record?.tile.entry ?? board.emptyRow
                exposed: slot.exposed && slot.landed
                opacity: exposed || (slot.exposed && board.reducedMotion) ? 1 : 0
                Behavior on opacity {
                    enabled: !board.reducedMotion
                    Anim { type: face.exposed ? Anim.DefaultEffects : Anim.FastEffects }
                }
                transform: Translate {
                    objectName: "shortcut-card-travel"
                    y: board.reducedMotion || (slot.landed && slot.exposed) ? 0
                        : slot.direction * (slot.exposed ? board.launchDistance + slot.height : Tokens.padding.extraLarge * 2)
                    Behavior on y {
                        enabled: !board.reducedMotion
                        // Same overshooting spatial curve as the shell's sidebar wrapper.
                        Anim { type: slot.exposed ? Anim.DefaultSpatial : Anim.FastSpatial }
                    }
                }
            }
        }
    }
}
