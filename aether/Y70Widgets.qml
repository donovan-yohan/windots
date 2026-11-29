pragma ComponentBehavior: Bound

import QtQuick
import Qt5Compat.GraphicalEffects as Effects
import Quickshell
import Quickshell.Hyprland as Windows
import Quickshell.Io
import Quickshell.Wayland
import Caelestia.Config
import qs.services

Scope {
    id: root

    readonly property var screens: Quickshell.screens.filter(s => /\bhyte\s+y70/i.test(s.model))
    readonly property var lamps: ToplevelManager.toplevels.values.filter(w =>
        w && !w.minimized && /^corner-lamp(?:\.exe)?$/i.test(w.appId))
    property PanelWindow mounted: null
    readonly property bool invertLamp: true

    readonly property date now: timeSource.date
    readonly property string shortDate: Qt.formatDate(now, "ddd MMM d").toUpperCase()
    readonly property string hours: Qt.formatTime(now, "hh")
    readonly property string minutes: Qt.formatTime(now, "mm")
    property double weatherReceivedAt: 0
    readonly property double weatherAge: now.getTime() - weatherReceivedAt
    readonly property bool weatherReady: Number.isFinite(Weather.cc?.tempC) && weatherReceivedAt > 0
        && weatherAge >= -60000 && weatherAge < 2 * 60 * 60 * 1000
    readonly property string summary: weatherReady
        ? `${Math.round(Weather.cc.tempC)}\u00b0C \u00b7 ${Weather.description}` : "Weather unavailable"
    FontLoader {
        id: aetherFace
        readonly property string appData: String(Quickshell.env("LOCALAPPDATA") ?? "").replace(/\\/g, "/")
        source: appData ? `file:///${appData}/Microsoft/Windows/Fonts/GoogleSansFlex-Aether-Variable.ttf` : ""
    }

    SystemClock {
        id: timeSource
        precision: SystemClock.Minutes
    }

    Connections {
        target: Weather
        function onCcChanged(): void { root.weatherReceivedAt = Date.now(); }
        function onLocChanged(): void { root.weatherReceivedAt = 0; }
    }

    Component.onCompleted: {
        if (Weather.cc)
            weatherReceivedAt = Date.now();
    }

    Variants {
        model: root.screens.length === 1 ? root.screens : []

        PanelWindow {
            id: panel
            required property ShellScreen modelData
            readonly property bool managedFullscreen: Windows.Hyprland.toplevels.values.some(w => {
                const info = w.lastIpcObject;
                return /^corner-lamp(?:\.exe)?$/i.test(info?.class ?? "") && info.fullscreen > 0
                    && info.at?.[0] === modelData.x && info.at?.[1] === modelData.y
                    && info.size?.[0] === modelData.width && info.size?.[1] === modelData.height;
            })
            readonly property var eligibleLamps: root.lamps.filter(w => w.screens.length === 1
                && w.screens.includes(modelData) && (w.fullscreen || panel.managedFullscreen))
            readonly property bool eligible: eligibleLamps.length === 1
            readonly property var clockFace: movingClock

            screen: modelData
            visible: true
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"
            WlrLayershell.namespace: "aether-y70-homescreen"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            // Outside dedicated lamp mode, the clock remains visible and click-through.
            mask: eligible ? null : passiveMask
            Region { id: passiveMask }

            Component.onCompleted: root.mounted = panel
            Component.onDestruction: {
                if (root.mounted === panel)
                    root.mounted = null;
            }

            function status(): var {
                const origin = surface.mapToGlobal(Qt.point(0, 0));
                return { display: modelData.name, visible: visible, eligible: eligible,
                    bounds: [origin.x, origin.y, surface.width, surface.height],
                    overlay: WlrLayershell.layer === WlrLayer.Overlay,
                    focusable: WlrLayershell.keyboardFocus !== WlrKeyboardFocus.None,
                    dashboard: surface.dashboard, agendaDepth: surface.agendaDepth,
                    pageProgress: surface.pageProgress, clockX: surface.clockX, dashboardX: surface.dashboardX,
                    demo: true, demoLights: surface.demoLights, accent: String(Colours.palette.m3primary) };
            }

            HomeSurface {
                id: surface
                anchors.fill: parent
                enabled: panel.eligible
                palette: Colours.palette
                typeface: Tokens.font.body.medium.family
                cornerRadius: Tokens.rounding.extraLarge
                reducedMotion: WinSettings.distroReduceMotion
            }
            ClockFace {
                id: movingClock
                parent: surface.clockSlot
                width: parent.width
                anchors.verticalCenter: parent.verticalCenter
                screenX: surface.clockX
                screenHeight: panel.modelData.height
                lampWindow: panel.eligible ? panel.eligibleLamps[0] : null
            }
            onEligibleChanged: {
                if (!eligible)
                    surface.reset();
            }
        }
    }

    component ClockFace: Item {
        id: face
        required property real screenX
        required property real screenHeight
        required property var lampWindow
        height: Math.ceil(readout.implicitHeight + 12)
        readonly property real digitSize: Math.round(width * 0.50)
        readonly property real captionSize: Math.max(12, Math.round(width * 0.045))
        readonly property string family: aetherFace.status === FontLoader.Ready ? aetherFace.name
            : Qt.fontFamilies().includes("GoogleSansFlex") ? "GoogleSansFlex" : "Segoe UI Variable Display"
        readonly property color ink: "#f2ae80"
        readonly property bool invertReady: lampEffect.item?.ready ?? false

        function reportGeometry(): var {
            return {
                family: face.family, faceLoaded: aetherFace.status === FontLoader.Ready,
                size: [readout.width, readout.height],
                center: readout.mapToGlobal(Qt.point(readout.width / 2, readout.height / 2)),
                digitWidths: [hoursRow.paintWidth, minutesRow.paintWidth],
                digitAdvances: [hoursRow.advance, minutesRow.advance],
                digitRowPitch: minutesRow.y - hoursRow.y,
                digitLetterSpacing: hoursRow.letterSpacing,
                minimumDigitWidth: hoursRow.minimumPaintWidth,
                fontFeatures: hoursRow.digitFeatures, fontAxes: hoursRow.digitAxes,
                digitGap: minutesRow.y + minutesRow.paintTop - hoursRow.y - hoursRow.paintBottom,
                dateGap: clockRows.y + hoursRow.y + hoursRow.paintTop - dateRow.y - dateRow.height,
                weatherGap: weatherRow.y - clockRows.y - minutesRow.y - minutesRow.paintBottom,
                lampEligible: face.lampWindow !== null,
                invertReady: face.invertReady,
                frame: lampEffect.item?.frameSize ?? null
            };
        }

        Item { id: composition; anchors.fill: parent }

        Column {
            id: readout
            parent: composition
            anchors.centerIn: parent
            width: parent.width * 0.9
            spacing: Math.max(2, Math.round(face.digitSize * 0.011))
            // A hidden item is still rendered into the glyph-mask texture.
            visible: !face.invertReady

            Text {
                id: dateRow
                width: parent.width
                text: root.shortDate
                horizontalAlignment: Text.AlignHCenter
                font.family: face.family
                font.weight: Font.DemiBold
                font.pixelSize: face.captionSize
                font.letterSpacing: face.captionSize * 0.13
                color: face.ink
            }
            Item { width: 1; height: Math.round(face.captionSize * 0.32) }
            Column {
                id: clockRows
                width: parent.width
                spacing: readout.spacing + 8

                Digits {
                    id: hoursRow
                    width: parent.width
                    value: root.hours
                    size: face.digitSize
                    family: face.family
                    ink: face.ink
                }
                Digits {
                    id: minutesRow
                    width: parent.width
                    value: root.minutes
                    size: face.digitSize
                    family: face.family
                    ink: face.ink
                }
            }
            Item { width: 1; height: Math.round(face.captionSize * 0.32) }
            Text {
                id: weatherRow
                width: parent.width
                text: root.summary
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                font.family: face.family
                font.weight: Font.DemiBold
                font.pixelSize: face.captionSize
                color: face.ink
            }
        }

        Loader {
            id: lampEffect
            parent: composition
            anchors.fill: parent
            active: root.invertLamp && face.lampWindow !== null
            sourceComponent: Item {
                id: effect
                readonly property size frameSize: lampFrame.sourceSize
                // Capture the one known fullscreen app window, never the desktop or our own overlay.
                // Refuse differently shaped frames instead of painting colours from the wrong location.
                readonly property bool ready: lampFrame.hasContent && frameSize.width > 0 && frameSize.height > 0
                    && Math.abs(frameSize.width * face.screenHeight / (frameSize.height * face.width) - 1) < 0.025

                ScreencopyView {
                    id: lampFrame
                    captureSource: face.lampWindow
                    live: true
                    paintCursor: false
                    width: face.width
                    height: face.screenHeight
                }
                ShaderEffectSource {
                    id: lampCrop
                    anchors.fill: parent
                    sourceItem: lampFrame
                    hideSource: true
                    visible: false
                    sourceRect: Qt.rect(face.screenX, (lampFrame.height - height) / 2, width, height)
                }
                Rectangle { id: white; anchors.fill: parent; color: "white"; visible: false }
                Effects.Blend {
                    id: inverted
                    anchors.fill: parent
                    source: lampCrop
                    foregroundSource: white
                    mode: "difference"
                    visible: false
                }
                ShaderEffectSource {
                    id: glyphMask
                    anchors.fill: parent
                    sourceItem: readout
                    sourceRect: Qt.rect(-readout.x, -readout.y, width, height)
                    visible: false
                }
                Effects.OpacityMask {
                    anchors.fill: parent
                    source: inverted
                    maskSource: glyphMask
                    visible: effect.ready
                }
            }
        }
    }

    component Digits: Item {
        id: digits
        required property string value
        required property real size
        required property string family
        required property color ink
        height: Math.ceil(reference.tightBoundingRect.height + 2)
        readonly property var digitFeatures: ({ tnum: 1, lnum: 1 })
        readonly property var digitAxes: ({ ROND: 100, opsz: 18 })
        readonly property int digitWeight: 640
        readonly property real baseLetterSpacing: size * 0.009
        // Measure the scale before tightening so the width floor doesn't undo the new spacing.
        readonly property real horizontalScale: Math.max(1, width * 0.60 / Math.max(1, calibrationPair.tightBoundingRect.width))
        readonly property real letterSpacing: baseLetterSpacing - 16 / horizontalScale
        readonly property real minimumPaintWidth: narrowPair.tightBoundingRect.width * horizontalScale
        readonly property real paintWidth: metrics.tightBoundingRect.width * horizontalScale
        readonly property real advance: metrics.advanceWidth * horizontalScale
        readonly property real paintTop: (height - metrics.tightBoundingRect.height) / 2
        readonly property real paintBottom: height - paintTop
        TextMetrics { id: metrics; font: glyph.font; text: digits.value }
        TextMetrics { id: reference; font: glyph.font; text: "0123456789" }
        TextMetrics { id: narrowPair; font: glyph.font; text: "11" }
        TextMetrics {
            id: calibrationPair
            text: "11"
            font.family: digits.family
            font.weight: digits.digitWeight
            font.pixelSize: Math.round(digits.size)
            font.kerning: false
            font.features: digits.digitFeatures
            font.variableAxes: digits.digitAxes
            font.letterSpacing: digits.baseLetterSpacing
        }

        Text {
            id: glyph
            text: digits.value
            width: digits.width
            horizontalAlignment: Text.AlignHCenter
            renderType: Text.CurveRendering
            font.family: digits.family
            font.weight: digits.digitWeight
            font.pixelSize: Math.round(digits.size)
            font.letterSpacing: digits.letterSpacing
            font.kerning: false
            font.features: digits.digitFeatures
            font.variableAxes: digits.digitAxes
            color: digits.ink
            y: digits.paintTop - metrics.tightBoundingRect.y - baselineOffset
            transform: Scale { origin.x: digits.width / 2; xScale: digits.horizontalScale }
        }
    }

    component HomeSurface: Item {
        id: home
        required property var palette
        required property string typeface
        required property real cornerRadius
        required property bool reducedMotion
        property bool dashboard: false
        property real agendaDepth: 0
        property real pageProgress: 0
        property string axis: ""
        property string startMode: ""
        property point startPoint
        property real startDepth: 0
        property real startPage: 0
        readonly property real maxAgenda: Math.min(height * 0.78, 1220)
        readonly property real minAgenda: Math.min(maxAgenda, 260)
        readonly property alias clockSlot: clockPage
        readonly property real clockX: clockPage.x
        readonly property real dashboardX: dashboardPage.x
        readonly property real agendaScroll: agendaList.contentY
        property var demoLights: [true, false, true, false, false, true]
        readonly property var rooms: [
            { name: "Office", lights: [{ name: "Desk lamp", slot: 0 }, { name: "Shelf lights", slot: 1 }] },
            { name: "Living room", lights: [{ name: "Floor lamp", slot: 2 }, { name: "Accent lights", slot: 3 }] },
            { name: "Bedroom", lights: [{ name: "Bedside lamp", slot: 4 }, { name: "Night light", slot: 5 }] }
        ]

        clip: true

        function reset(): void {
            startMode = "";
            axis = "";
            pageSettle.stop();
            agendaSettle.stop();
            dashboard = false;
            pageProgress = 0;
            agendaDepth = 0;
        }

        function begin(mode: string, origin: point): void {
            if (startMode !== "")
                return;
            pageSettle.stop();
            agendaSettle.stop();
            startMode = mode;
            startPoint = origin;
            startDepth = agendaDepth;
            startPage = pageProgress;
            axis = "";
        }

        function progress(mode: string, position: point): void {
            if (startMode !== mode)
                return;
            const dx = position.x - startPoint.x;
            const dy = position.y - startPoint.y;
            const x = Math.abs(dx);
            const y = Math.abs(dy);
            if (axis === "") {
                if ((mode === "base" || mode === "dashboard" || mode === "page")
                        && startDepth === 0 && x >= 18 && x > y * 1.30)
                    axis = "horizontal";
                else if (mode !== "page" && y >= 18 && y > x * 1.30)
                    axis = "vertical";
            }
            if (axis === "horizontal") {
                pageProgress = Math.max(0, Math.min(1, startPage + dx / width));
            } else if (axis === "vertical" && (mode !== "scrim" || dy < 0 || startDepth > agendaDepth)) {
                const upper = mode === "scrim" ? startDepth : maxAgenda;
                agendaDepth = Math.max(0, Math.min(upper, startDepth + dy));
            }
        }

        function finish(mode: string, released: bool): void {
            if (startMode !== mode)
                return;
            if (axis === "horizontal" && released && pageProgress !== 0.5)
                dashboard = pageProgress > 0.5;
            let depth = startDepth;
            if (axis === "vertical" && released) {
                if (agendaDepth < (startDepth > 0 ? 150 : 85))
                    depth = 0;
                else
                    depth = Math.max(minAgenda, agendaDepth);
            }
            startMode = "";
            axis = "";
            settlePage();
            settleAgenda(depth);
        }

        function settlePage(): void {
            const dest = dashboard ? 1 : 0;
            if (reducedMotion)
                pageProgress = dest;
            else if (pageProgress !== dest) {
                pageSettle.to = dest;
                pageSettle.restart();
            }
        }

        function settleAgenda(depth: real): void {
            agendaSettle.stop();
            if (reducedMotion)
                agendaDepth = depth;
            else if (agendaDepth !== depth) {
                agendaSettle.to = depth;
                agendaSettle.restart();
            }
        }

        function toggle(slot: int): void {
            if (dashboard && agendaDepth === 0 && startMode === "")
                demoLights = demoLights.map((on, index) => index === slot ? !on : on);
        }

        NumberAnimation { id: pageSettle; target: home; property: "pageProgress"; duration: 215; easing.type: Easing.OutCubic }
        NumberAnimation { id: agendaSettle; target: home; property: "agendaDepth"; duration: 190; easing.type: Easing.OutCubic }

        // The lamp remains behind both moving pages. Gestures start without a visible button.
        Item {
            anchors.fill: parent
            enabled: home.agendaDepth === 0 || home.startMode === "base"
            Swipe { owner: home; mode: "base" }
        }

        Item {
            id: clockPage
            x: home.pageProgress * home.width
            width: home.width
            height: home.height
            // Paint only; pointer gestures are owned by the surface.
            enabled: false
        }

        Item {
            id: dashboardPage
            x: (home.pageProgress - 1) * width
            width: parent.width
            height: parent.height
            visible: home.pageProgress > 0

            // Empty areas and the title allow the same directional gestures as the lamp page.
            Item {
                anchors.fill: parent
                enabled: home.agendaDepth === 0 || home.startMode === "dashboard"
                Swipe { owner: home; mode: "dashboard" }
            }

            Rectangle {
                id: dashboardHeading
                x: 38
                y: Math.min(home.height * 0.12, 250)
                width: parent.width - 2 * x
                height: pageTitle.height + 44
                radius: home.cornerRadius
                color: home.palette.m3surfaceContainer

                Column {
                    id: pageTitle
                    x: 22
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 7
                    Label { text: "Home Assistant"; face: home.typeface; ink: home.palette.m3onSurface; size: 46; weight: Font.DemiBold }
                    Label { text: "Demo controls"; face: home.typeface; ink: home.palette.m3primary; size: 22 }
                }
            }

            Flickable {
                id: roomList
                x: 38
                y: dashboardHeading.y + dashboardHeading.height + 48
                width: parent.width - 2 * x
                height: Math.max(0, Math.min(roomGroups.height, parent.height - y - 38))
                contentWidth: width
                contentHeight: roomGroups.height
                clip: true
                interactive: contentHeight > height
                boundsBehavior: Flickable.StopAtBounds
                flickableDirection: Flickable.VerticalFlick
                enabled: home.agendaDepth === 0

                Swipe { owner: home; mode: "page"; yAxis.enabled: false }

                Column {
                    id: roomGroups
                    width: roomList.width
                    spacing: 30

                    Repeater {
                        model: home.rooms
                        delegate: Column {
                            id: group
                            required property var modelData
                            width: roomGroups.width
                            spacing: 12

                            Rectangle {
                                width: roomName.implicitWidth + 34
                                height: 42
                                radius: height / 2
                                color: home.palette.m3surfaceContainer
                                Label {
                                    id: roomName
                                    anchors.centerIn: parent
                                    text: group.modelData.name
                                    face: home.typeface
                                    ink: home.palette.m3onSurface
                                    size: 25
                                    weight: Font.DemiBold
                                }
                            }
                            Row {
                                width: parent.width
                                spacing: 12
                                Repeater {
                                    model: group.modelData.lights
                                    delegate: Rectangle {
                                        id: light
                                        required property var modelData
                                        readonly property bool on: home.demoLights[modelData.slot]
                                        width: (group.width - 12) / 2
                                        height: 138
                                        radius: home.cornerRadius
                                        color: on ? home.palette.m3secondaryContainer : home.palette.m3surfaceContainerHigh
                                        Accessible.role: Accessible.CheckBox
                                        Accessible.name: modelData.name
                                        Accessible.checked: on
                                        Accessible.onPressAction: home.toggle(modelData.slot)
                                        TapHandler { onTapped: home.toggle(light.modelData.slot) }

                                        Column {
                                            x: 22
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: parent.width - 44
                                            spacing: 13
                                            Label {
                                                width: parent.width
                                                text: light.modelData.name
                                                elide: Text.ElideRight
                                                face: home.typeface
                                                ink: light.on ? home.palette.m3onSecondaryContainer : home.palette.m3onSurface
                                                size: 25
                                                weight: Font.DemiBold
                                            }
                                            Label {
                                                text: light.on ? "On" : "Off"
                                                face: home.typeface
                                                ink: light.on ? home.palette.m3onSecondaryContainer : home.palette.m3onSurfaceVariant
                                                size: 22
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        Item {
            anchors.fill: parent
            visible: home.agendaDepth > 0
            enabled: home.startMode === "" || home.startMode === "scrim" || home.startMode === "grip"

            Rectangle {
                anchors { top: sheet.bottom; bottom: parent.bottom; left: parent.left; right: parent.right }
                color: Qt.rgba(0, 0, 0, 0.32 * Math.min(1, home.agendaDepth / 240))
                TapHandler { onTapped: home.settleAgenda(0) }
                Swipe { owner: home; mode: "scrim" }
            }

            Rectangle {
                id: sheet
                width: parent.width
                height: home.agendaDepth
                color: home.palette.m3surfaceContainer
                bottomLeftRadius: home.cornerRadius
                bottomRightRadius: home.cornerRadius
                clip: true

                Column {
                    id: agendaHeading
                    width: parent.width - 76
                    x: 38
                    y: 35
                    spacing: 8
                    Label { text: "Agenda"; face: home.typeface; ink: home.palette.m3onSurface; size: 48; weight: Font.DemiBold }
                    Label { text: "Sample events"; face: home.typeface; ink: home.palette.m3primary; size: 23 }
                }

                ListView {
                    id: agendaList
                    anchors { top: agendaHeading.bottom; topMargin: 16; left: parent.left; right: parent.right; leftMargin: 38; rightMargin: 38 }
                    height: Math.max(0, agendaGrip.y - y)
                    clip: true
                    model: sampleEvents
                    spacing: 8
                    boundsBehavior: Flickable.StopAtBounds
                    section.property: "day"
                    section.delegate: Label {
                        required property string section
                        height: 40
                        verticalAlignment: Text.AlignVCenter
                        text: section
                        face: home.typeface
                        ink: home.palette.m3onSurfaceVariant
                        size: 24
                        weight: Font.DemiBold
                    }
                    delegate: Rectangle {
                        id: event
                        required property string title
                        required property string time
                        width: ListView.view.width
                        height: 88
                        radius: home.cornerRadius * 0.72
                        color: home.palette.m3surfaceContainerHigh

                        Column {
                            x: 22
                            width: parent.width - 44
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 6
                            Label { width: parent.width; text: event.title; elide: Text.ElideRight; face: home.typeface; ink: home.palette.m3onSurface; size: 25 }
                            Label { text: event.time; face: home.typeface; ink: home.palette.m3onSurfaceVariant; size: 20 }
                        }
                    }
                }

                Item {
                    id: agendaGrip
                    anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                    height: 54
                    Accessible.role: Accessible.Button
                    Accessible.name: "Close agenda"
                    Accessible.onPressAction: home.settleAgenda(0)
                    TapHandler { onTapped: home.settleAgenda(0) }
                    Swipe { owner: home; mode: "grip" }
                    Rectangle {
                        anchors.centerIn: parent
                        width: 62
                        height: 5
                        radius: height / 2
                        color: home.palette.m3onSurfaceVariant
                    }
                }
            }
        }

        ListModel {
            id: sampleEvents
            ListElement { day: "Today"; time: "10:00–10:30"; title: "Coffee catch-up" }
            ListElement { day: "Today"; time: "14:00–15:00"; title: "Focus block" }
            ListElement { day: "Today"; time: "18:30–19:30"; title: "Dinner" }
            ListElement { day: "Tomorrow"; time: "All day"; title: "Studio day" }
            ListElement { day: "Tomorrow"; time: "11:30–12:00"; title: "Design review" }
            ListElement { day: "Tomorrow"; time: "16:00–16:30"; title: "Take a walk" }
        }
    }

    component Swipe: DragHandler {
        id: drag
        required property Item owner
        required property string mode
        target: null
        dragThreshold: 9
        onActiveTranslationChanged: {
            if (active)
                owner.progress(mode, centroid.scenePosition);
        }
        onGrabChanged: (transition, point) => {
            if (transition === PointerDevice.GrabExclusive) {
                owner.begin(mode, point.scenePressPosition);
                owner.progress(mode, point.scenePosition);
            } else if (transition === PointerDevice.UngrabExclusive) {
                const released = point.state === EventPoint.Released;
                if (released)
                    owner.progress(mode, point.scenePosition);
                owner.finish(mode, released);
            } else if (transition === PointerDevice.CancelGrabExclusive) {
                owner.finish(mode, false);
            }
        }
    }

    component Label: Text {
        id: label
        required property string face
        required property color ink
        required property int size
        property int weight: Font.Normal
        font.family: label.face
        font.pixelSize: label.size
        font.weight: label.weight
        color: label.ink
        textFormat: Text.PlainText
    }

    IpcHandler {
        target: "y70widgets"
        function status(): string { return JSON.stringify(root.mounted?.status() ?? null); }
    }

    IpcHandler {
        target: "y70clock"
        function status(): string {
            const panel = root.mounted;
            const face = panel?.clockFace;
            return JSON.stringify({
                displays: Quickshell.screens.map(s => ({ name: s.name, model: s.model, x: s.x, y: s.y,
                    width: s.width, height: s.height })),
                panel: face ? { display: panel.screen.name, visible: panel.visible && face.screenX < face.width,
                    width: face.width, height: face.height,
                    overlay: panel.WlrLayershell.layer === WlrLayer.Overlay,
                    focusable: panel.WlrLayershell.keyboardFocus !== WlrKeyboardFocus.None } : null,
                lamp: root.lamps.map(w => ({ app: w.appId, fullscreen: w.fullscreen, displays: w.screens.map(s => s.name) })),
                date: root.shortDate, time: `${root.hours}:${root.minutes}`, weather: root.summary,
                geometry: face?.reportGeometry() ?? null
            });
        }
    }
}
