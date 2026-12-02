pragma ComponentBehavior: Bound

import QtQuick
import QtQuick3D
import "Scene.js" as Scene

Item {
    id: root
    readonly property var registration: Scene.data
    property url cover
    property bool playing: false
    property real trackProgress: -1
    property real needleProgress: trackProgress
    property string readoutTitle: ""
    property string readoutArtist: ""
    property int readoutElapsed: -1
    property int readoutDuration: -1
    property real volume: 0.7125
    property var playerOwner: null
    property var volumeOwner: null
    property bool canToggle: false
    property bool canNext: false
    property bool canPrevious: false
    property bool canStop: false
    property bool canSetVolume: false
    property bool canSeek: false
    property var seekTrack: null
    property real seekDuration: 0
    property bool reduceMotion: false
    property bool useVinylFinish: !!registration.vinylFinish
    property bool useTonearmFinish: bambooDeck
    property bool showBearingBase: !!registration.bearingBase
    signal toggleRequested(var owner)
    signal nextRequested(var owner)
    signal previousRequested(var owner)
    signal stopRequested(var owner)
    signal volumeRequested(var owner, real value)
    signal seekRequested(var owner, var track, real duration, real fraction)

    readonly property real spinDegrees: spin.angle
    readonly property string heldControl: pointer.held
    readonly property bool rotary: !!registration.rotary
    readonly property bool hasTopFader: !!registration.topFader
    readonly property var controlKeys: rotary ? ["record", "previous", "toggle", "next", "stop", "volume"]
                                               : hasTopFader ? ["record", "previous", "toggle", "next", "volume"]
                                                             : ["record", "previous", "toggle", "next"]
    readonly property real transportStroke: rotary ? .36 : hasTopFader ? .22 : .75
    readonly property real buttonTravel: rotary ? keyToggle.z - registration.pivots.toggle[2] : keyToggle.y - registration.pivots.toggle[1]
    readonly property real volumeAngle: thumb.eulerRotation.z
    readonly property vector3d faderPosition: thumb.position
    readonly property bool pauseMarkVisible: pauseMark.visible
    readonly property real stylusAngle: arm.eulerRotation.y
    readonly property bool photographicFinish: !!registration.photographicFinish
    readonly property bool bambooDeck: !!registration.bambooDeck
    readonly property string displayFont: dots.status === FontLoader.Ready ? dots.name : (Qt.platform.os === "osx" ? "Menlo" : "Consolas")
    readonly property bool displayLit: !!registration.readout && (readoutTitle.trim() !== "" || readoutArtist.trim() !== "")
    readonly property string displayTime: readoutElapsed < 0 ? "" : timecode(readoutElapsed)
        + (readoutDuration < 0 ? "" : " / " + timecode(readoutDuration))
    readonly property bool seekEnabled: !!registration.needleSeek && canSeek && playerOwner !== null
                                        && seekTrack != null && Number.isFinite(seekDuration) && seekDuration > 0
                                        && visible && enabled

    FontLoader {
        id: dots
        source: root.bambooDeck ? Qt.resolvedUrl("Doto.ttf") : ""
    }

    function stylusRadius(): real {
        const point = arm.mapPositionToScene(vector(registration.arm.tip))
        const centre = vector(registration.pivots.record)
        return Math.hypot(point.x - centre.x, point.z - centre.z)
    }
    onPlayerOwnerChanged: {
        if (pointer.held !== "volume") pointer.clear()
    }
    onVolumeOwnerChanged: {
        if (pointer.held === "volume") pointer.clear()
    }
    onSeekTrackChanged: if (pointer.held === "seek") pointer.clear()
    onSeekDurationChanged: if (pointer.held === "seek") pointer.clear()
    onSeekEnabledChanged: if (!seekEnabled && pointer.held === "seek") pointer.clear()
    onReduceMotionChanged: if (reduceMotion) needleVisual.reset()
    onVisibleChanged: if (!visible) needleVisual.reset()

    function vector(numbers) { return Qt.vector3d(...numbers) }
    function rotation(numbers) { return Qt.quaternion(...numbers) }
    function localPoint(point) {
        const c = registration.crop
        return Qt.point((point[0] - c[0]) * width / c[2], (point[1] - c[1]) * height / c[3])
    }
    function timecode(seconds: int): string {
        const minutes = Math.floor(seconds / 60)
        const sec = String(seconds % 60).padStart(2, "0")
        return minutes < 60 ? `${minutes}:${sec}`
                            : `${Math.floor(minutes / 60)}:${String(minutes % 60).padStart(2, "0")}:${sec}`
    }
    function canAct(control) {
        if (control === "seek") return seekEnabled
        if (control === "toggle" || control === "record") return playerOwner !== null && canToggle
        if (control === "previous") return playerOwner !== null && canPrevious
        if (control === "next") return playerOwner !== null && canNext
        if (control === "stop") return playerOwner !== null && canStop
        return control === "volume" && volumeOwner !== null && canSetVolume
    }
    // Reconstruct the ray from the cropped, asymmetric frustum in logical coordinates.
    function viewRay(x, y): vector3d {
        return eye.mapDirectionToScene(Qt.vector3d(eye.left + (eye.right - eye.left) * x / width,
             eye.top - (eye.top - eye.bottom) * y / height, -eye.clipNear)).normalized()
    }
    function topRailSample(x, y): point {
        const a = localPoint(registration.points.rail[0])
        const b = localPoint(registration.points.rail[1])
        const dx = b.x - a.x, dy = b.y - a.y
        const t = boundedVolume(((x-a.x)*dx + (y-a.y)*dy) / (dx*dx + dy*dy))
        return Qt.point(a.x + dx*t, a.y + dy*t)
    }
    function discRadiusAt(x, y): real {
        const ray = viewRay(x, y)
        const centre = vector(registration.pivots.record)
        const t = (centre.y - eye.scenePosition.y) / ray.y
        return t > 0 ? Math.hypot(eye.scenePosition.x + ray.x*t - centre.x,
                                 eye.scenePosition.z + ray.z*t - centre.z) : -1
    }
    function seekAt(x, y): real {
        const radius = discRadiusAt(x, y)
        const limits = registration.arm.grooveRadii
        return radius >= 0 ? boundedVolume((limits[0] - radius) / (limits[0] - limits[1])) : -1
    }
    function projectedNeedle(): point {
        const screen = viewport.mapFrom3DScene(arm.mapPositionToScene(vector(registration.arm.grip)))
        return Qt.point(screen.x, screen.y)
    }
    function scrubFraction(x, y, down, offset): real {
        const target = seekAt(x, y)
        const dx = (x-down.x)*registration.crop[2]/width
        const dy = (y-down.y)*registration.crop[3]/height
        // Fade the grab offset as the pointer moves away from the raised headshell.
        return target < 0 ? -1 : boundedVolume(target + offset*(1 - Math.min(1,Math.hypot(dx,dy)/24)))
    }
    function projectedGroove(fraction): point {
        const c = vector(registration.pivots.record), limits = registration.arm.grooveRadii
        const r = limits[0] + (limits[1] - limits[0])*fraction
        const screen = viewport.mapFrom3DScene(Qt.vector3d(c.x - r, c.y, c.z))
        return Qt.point(screen.x, screen.y)
    }
    function hit(x, y) {
        if (x < 0 || y < 0 || x >= width || y >= height) return ""
        const model = viewport.rayPick(eye.scenePosition, viewRay(x, y)).objectHit
        if (model && model.objectName) {
            if (model.objectName === "hardware" || model.objectName === "arm") return ""
            if (model.objectName === "needle") return seekEnabled ? "seek" : ""
            if (model.objectName === "record" && registration.needleSeek) {
                const radius = discRadiusAt(x, y)
                // The label keeps play/pause; the surrounding playable surface seeks.
                if (radius >= registration.arm.grooveRadii[1] - .42) return seekEnabled ? "seek" : ""
            }
            return model.objectName === "spindle" ? "record" : model.objectName
        }
        if (rotary) return ""
        if (hasTopFader) {
            const p = topRailSample(x, y)
            return Math.hypot((x - p.x) * registration.crop[2] / width,
                              (y - p.y) * registration.crop[3] / height) <= 6 ? "volume" : ""
        }
        const a = localPoint(registration.points.rail[0])
        const b = localPoint(registration.points.rail[1])
        return x >= a.x - 6 * width / 570 && x <= b.x + 6 * width / 570
            && Math.abs(y - a.y) <= 9 * height / 223 ? "volume" : ""
    }
    function projectedPivot(name) {
        return viewport.mapFrom3DScene(vector(registration.pivots[name]).plus(Qt.vector3d(0, 0.6, 0)))
    }
    function levelAt(x, y) {
        if (hasTopFader) {
            const p = topRailSample(x, y)
            const a = registration.topFader[0], b = registration.topFader[1]
            const ray = viewRay(p.x, p.y)
            const t = root.bambooDeck ? (a[2] - eye.scenePosition.z) / ray.z : (a[1] - eye.scenePosition.y) / ray.y
            const wx = eye.scenePosition.x + ray.x * t
            return boundedVolume((wx - a[0]) / (b[0] - a[0]))
        }
        const a = localPoint(registration.points.rail[0])
        const b = localPoint(registration.points.rail[1])
        return Math.min(1, Math.max(0, (x - a.x) / (b.x - a.x)))
    }
    function boundedVolume(value: real): real { return Math.min(1, Math.max(0, value)) }

    QtObject {
        id: needleVisual
        readonly property real target: Number.isFinite(root.needleProgress) ? root.boundedVolume(root.needleProgress) : 0
        readonly property real shown: pointer.held === "seek" ? pointer.seekDraft : root.boundedVolume(target + offset)
        property real previousTarget: 0
        property real offset: 0
        property bool initialized: false

        function reset(): void {
            needleEase.stop()
            offset = 0
        }

        function easeFrom(fraction: real): void {
            needleEase.stop()
            if (!root.visible || root.reduceMotion || Math.abs(fraction - target) < .00001) {
                offset = 0
                return
            }
            offset = fraction - target
            needleEase.from = offset
            needleEase.restart()
        }

        onTargetChanged: {
            const previous = previousTarget
            previousTarget = target
            // Routine clock samples move the target directly. Ease only discontinuities,
            // and let the ease offset decay even if playback continues during it.
            const limit = root.seekDuration > 0 ? Math.min(.025, 1.25 / root.seekDuration) : .015
            if (initialized && pointer.held !== "seek" && Math.abs(target - previous) > limit)
                easeFrom(root.boundedVolume(previous + offset))
        }
        Component.onCompleted: {
            previousTarget = target
            initialized = true
        }
    }

    NumberAnimation {
        id: needleEase
        target: needleVisual
        property: "offset"
        to: 0
        duration: 300
        easing.type: Easing.InOutCubic
    }

    // Source-matched shaded meshes; album faces use a square center crop, not a stretched cover.
    View3D {
        id: viewport
        anchors.fill: parent
        camera: eye
        environment: SceneEnvironment {
            backgroundMode: SceneEnvironment.Transparent
            antialiasingMode: SceneEnvironment.MSAA
            antialiasingQuality: SceneEnvironment.High
        }
        FrustumCamera {
            id: eye
            position: root.vector(root.registration.camera.position)
            rotation: root.rotation(root.registration.camera.rotation)
            clipNear: 5
            clipFar: 600
            left: root.registration.camera.frustum[0]
            right: root.registration.camera.frustum[1]
            bottom: root.registration.camera.frustum[2]
            top: root.registration.camera.frustum[3]
        }
        DirectionalLight {
            rotation: root.rotation(root.registration.sunRotation)
            brightness: root.bambooDeck ? .62 : root.photographicFinish ? .46 : .75
            color: root.bambooDeck ? "#ffe1b4" : root.photographicFinish ? "#fff3df" : "#fff1dc"
            ambientColor: "#908983"
        }
        DirectionalLight {
            eulerRotation: Qt.vector3d(-40, -30, 0)
            brightness: root.bambooDeck ? .26 : root.photographicFinish ? .48 : .24
            color: root.bambooDeck ? "#f7e6cd" : root.photographicFinish ? "#eff4e7" : "#ffede2"
        }

        Loader3D {
            active: root.displayLit
            sourceComponent: Model {
                source: "#Rectangle"
                pickable: false
                position: root.vector(root.registration.readout.center)
                rotation: root.rotation(root.registration.readout.rotation)
                scale: Qt.vector3d(root.registration.readout.width / 100, root.registration.readout.height / 100, 1)
                materials: PrincipledMaterial {
                    lighting: PrincipledMaterial.NoLighting
                    alphaMode: PrincipledMaterial.Blend
                    cullMode: Material.NoCulling
                    baseColorMap: Texture {
                        sourceItem: Item {
                            id: displaySurface
                            // Match the lens aspect so a texture pixel has the same scale on both axes.
                            width: root.bambooDeck
                                ? Math.round(height * root.registration.readout.width / root.registration.readout.height)
                                : 704
                            height: 218
                            readonly property real sideInset: 12 * width / 704

                            Text {
                                x: displaySurface.sideInset; y: 6
                                width: displaySurface.width - 2 * displaySurface.sideInset; height: 100
                                verticalAlignment: Text.AlignVCenter
                                text: root.readoutTitle
                                textFormat: Text.PlainText
                                elide: Text.ElideRight
                                font.family: root.displayFont
                                font.pixelSize: 72; font.weight: root.bambooDeck ? Font.Black : Font.DemiBold
                                color: "#ffd49a"
                            }
                            Text {
                                id: time
                                anchors.right: parent.right; anchors.rightMargin: displaySurface.sideInset
                                y: 112; height: 96
                                verticalAlignment: Text.AlignVCenter
                                text: root.displayTime
                                font.family: root.displayFont
                                font.pixelSize: text.length > 15 ? 44 : 50
                                font.weight: root.bambooDeck ? Font.Black : Font.Normal
                                color: "#f3b974"
                            }
                            Text {
                                anchors.left: parent.left; anchors.leftMargin: displaySurface.sideInset
                                anchors.right: time.left; anchors.rightMargin: 22
                                y: 112; height: 96
                                verticalAlignment: Text.AlignVCenter
                                text: root.readoutArtist
                                textFormat: Text.PlainText
                                elide: Text.ElideRight
                                font.family: root.displayFont
                                font.pixelSize: 51
                                font.weight: root.bambooDeck ? Font.Black : Font.Normal
                                color: "#e4ac73"
                            }
                        }
                    }
                }
            }
        }

        CustomMaterial {
            id: vinylFinish
            shadingMode: CustomMaterial.Unshaded
            vertexShader: "vinyl.vert"
            fragmentShader: "vinyl.frag"
            readonly property vector2d spindleXZ: Qt.vector2d(root.registration.pivots.record[0], root.registration.pivots.record[2])
            readonly property real discRadius: root.registration.vinylFinish?.radius ?? 21.96
        }

        component TonearmFinish: CustomMaterial {
            required property real surfaceKind
            shadingMode: CustomMaterial.Unshaded
            vertexShader: "tonearm.vert"
            fragmentShader: "tonearm.frag"
        }

        TonearmFinish { id: armMetal; surfaceKind: 0 }
        TonearmFinish { id: armGraphite; surfaceKind: 1 }
        TonearmFinish { id: armCartridge; surfaceKind: 2 }

        component BearingFinish: CustomMaterial {
            required property real surfaceKind
            readonly property real baseBottom: root.registration.bearingBase?.bottom ?? -9
            shadingMode: CustomMaterial.Unshaded
            vertexShader: "tonearm.vert"
            fragmentShader: "live_bearing.frag"
        }

        BearingFinish { id: anodizedMetal; surfaceKind: 0 }
        BearingFinish { id: turnedMetal; surfaceKind: 1 }
        BearingFinish { id: darkPolymer; surfaceKind: 2 }
        BearingFinish { id: moldedCartridge; surfaceKind: 3 }
        BearingFinish { id: collarIndex; surfaceKind: 4 }

        component Parts: Node {
            id: group
            required property string part
            property real stroke: 0
            property bool frontAction: false
            readonly property vector3d pivotPoint: root.vector(root.registration.pivots[part] || [0, 0, 0])
            x: pivotPoint.x
            y: pivotPoint.y - (frontAction ? 0 : stroke)
            z: pivotPoint.z - (frontAction ? stroke : 0)
            Behavior on stroke {
                enabled: !root.reduceMotion
                NumberAnimation { duration: 78; easing.type: Easing.OutCubic }
            }
            Repeater3D {
                model: (root.registration.meshes[group.part] ?? []).concat(
                    group.part === "arm" ? root.registration.meshes.needle ?? [] : [])
                Model {
                    id: meshModel
                    required property var modelData
                    objectName: modelData.name.startsWith("needle_") ? "needle" : group.part
                    pickable: group.part !== "playMark" && group.part !== "pauseMark" && group.part !== "bearingBase"
                    source: Qt.resolvedUrl("meshes/" + modelData.name + "_mesh.mesh")
                    materials: {
                        const material = meshModel.modelData.material
                        if (material === "VinylCharcoal" && root.useVinylFinish) return [vinylFinish]
                        if (group.part === "bearingBase") {
                            if (material === "BaseMachined") return [turnedMetal]
                            if (material === "BaseIndex") return [collarIndex]
                            if (material === "BaseAnodized") return [anodizedMetal]
                            return [darkPolymer]
                        }
                        if (group.part === "arm" && root.bambooDeck && root.useTonearmFinish) {
                            if (root.registration.bearingBase) {
                                if (material === "AgedBrass") return [anodizedMetal]
                                if (material === "RubberAndMarkings") return [darkPolymer]
                                if (material === "Jade") return [moldedCartridge]
                            }
                            if (material === "AgedBrass") return [armMetal]
                            if (material === "RubberAndMarkings") return [armGraphite]
                            if (material === "Jade") return [armCartridge]
                        }
                        return [standardFinish]
                    }
                    PrincipledMaterial {
                        id: standardFinish
                        readonly property var palette: ({
                            VinylCharcoal: "#23272a", VinylGroove: "#3d4140", IvoryKeys: "#e8dcca",
                            RubberAndMarkings: "#272523", AgedBrass: "#9f7241", BrassHighlight: "#d8ac72",
                            Walnut: "#694630", Walnut_Endgrain: "#67452e", TonearmSatinMetal: "#aaa69a",
                            Enamel: "#e5cda5", Jade: "#3f6251"
                        })
                        readonly property bool brushedArm: root.photographicFinish && group.part === "arm"
                            && meshModel.modelData.material === "AgedBrass"
                        readonly property var bambooPalette: ({ AgedBrass: "#57545a", Jade: "#29272a",
                            IvoryKeys: "#b8ac97", Enamel: "#343236", RubberAndMarkings: "#313039" })
                        readonly property bool anodized: root.bambooDeck && meshModel.modelData.material === "AgedBrass"
                        baseColor: root.bambooDeck && bambooPalette[meshModel.modelData.material]
                            ? bambooPalette[meshModel.modelData.material]
                            : brushedArm ? "#aa9f86" : palette[meshModel.modelData.material] || "#464447"
                        roughness: anodized ? .31 : brushedArm ? .35 : root.photographicFinish || root.bambooDeck ? .51 : .68
                        metalness: anodized ? .32 : brushedArm ? .48 : 0
                        specularAmount: anodized ? .53 : root.photographicFinish ? .39 : .28
                    }
                }
            }
        }

        Parts { part: "hardware" }
        Parts { part: "bearingBase"; visible: root.showBearingBase }
        Parts {
            id: arm
            part: "arm"
            eulerRotation.y: {
                const angles = root.registration.arm.angles
                const slot = needleVisual.shown * (angles.length - 1)
                const lower = Math.floor(slot)
                return angles[lower] + (angles[Math.ceil(slot)] - angles[lower]) * (slot - lower)
            }
        }
        Parts { part: "spindle" }
        Parts { part: "previous"; frontAction: root.rotary; stroke: pointer.held === part ? root.transportStroke : 0 }
        Parts { id: keyToggle; part: "toggle"; frontAction: root.rotary; stroke: pointer.held === part ? root.transportStroke : 0 }
        Parts { part: "next"; frontAction: root.rotary; stroke: pointer.held === part ? root.transportStroke : 0 }
        Parts { part: "stop"; frontAction: true; stroke: pointer.held === part ? .36 : 0 }
        Parts { part: "playMark"; visible: root.hasTopFader && !root.playing; y: keyToggle.y }
        Parts { id: pauseMark; part: "pauseMark"; visible: root.hasTopFader && root.playing; y: keyToggle.y }
        Parts {
            id: thumb
            part: "volume"
            readonly property real level: pointer.held === part ? pointer.proposedVolume : root.boundedVolume(root.volume)
            x: root.hasTopFader ? root.registration.topFader[0][0]
                                   + (root.registration.topFader[1][0] - root.registration.topFader[0][0]) * level
                                : pivotPoint.x + (root.rotary ? 0 : 40 * (level - .7125))
            eulerRotation.z: root.rotary ? (.5 - level)*270 : 0
            stroke: !root.rotary && !root.hasTopFader && pointer.held === part ? 0.26 : 0
        }
        Parts {
            id: spin
            part: "record"
            property real angle: 0
            eulerRotation.y: angle
            FrameAnimation {
                running: root.visible && root.playing && !root.reduceMotion
                onTriggered: spin.angle = (spin.angle - Math.min(frameTime, 0.05) * 200 + 360) % 360
            }
            Model {
                objectName: "record"
                pickable: true
                source: Qt.resolvedUrl("meshes/album_Artwork_mesh.mesh")
                materials: PrincipledMaterial {
                    lighting: PrincipledMaterial.NoLighting
                    baseColorMap: Texture {
                        sourceItem: Rectangle {
                            width: 256
                            height: 256
                            color: "#39332d"
                            Image {
                                anchors.fill: parent
                                source: root.cover
                                asynchronous: true
                                sourceSize: Qt.size(512, 512)
                                fillMode: Image.PreserveAspectCrop
                                clip: true
                            }
                        }
                    }
                }
            }
        }
    }

    MouseArea {
        id: pointer
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton
        hoverEnabled: true
        cursorShape: root.canAct(root.hit(mouseX, mouseY)) ? Qt.PointingHandCursor : Qt.ArrowCursor
        property string held: ""
        property var pressedOwner: null
        property real proposedVolume: 0
        property real volumeStartX: 0
        property real volumeStart: 0
        property var pressedTrack: null
        property real pressedDuration: 0
        property real seekDraft: 0
        property real seekOffset: 0
        property point seekDown: Qt.point(0, 0)

        function clear() {
            if (held === "seek") needleVisual.easeFrom(seekDraft)
            held = ""
            pressedOwner = null
            pressedTrack = null
        }
        onPressed: mouse => {
            const control = root.hit(mouse.x, mouse.y)
            if (!root.canAct(control)) {
                mouse.accepted = false
                return
            }
            pressedOwner = control === "volume" ? root.volumeOwner : root.playerOwner
            if (control === "seek") {
                const target = root.seekAt(mouse.x, mouse.y)
                if (target < 0) { clear(); mouse.accepted = false; return }
                // A grab on the raised headshell must not jump under the pointer.
                const model = viewport.rayPick(eye.scenePosition, root.viewRay(mouse.x, mouse.y)).objectHit
                const onNeedle = model?.objectName === "needle"
                pressedTrack = root.seekTrack
                pressedDuration = root.seekDuration
                const progress = needleVisual.shown
                seekOffset = onNeedle ? progress - target : 0
                seekDown = Qt.point(mouse.x, mouse.y)
                seekDraft = root.boundedVolume(target + seekOffset)
            } else if (control === "volume") {
                volumeStartX = mouse.x
                volumeStart = root.boundedVolume(root.volume)
                proposedVolume = root.rotary ? volumeStart : root.levelAt(mouse.x, mouse.y)
            }
            held = control
            if (control === "seek") needleVisual.reset()
        }
        onPositionChanged: mouse => {
            if (held === "seek") {
                const target = root.scrubFraction(mouse.x, mouse.y, seekDown, seekOffset)
                if (target >= 0) seekDraft = target
            }
            if (held === "volume") proposedVolume = root.rotary
                ? root.boundedVolume(volumeStart + (mouse.x - volumeStartX) / (root.width * .24))
                : root.levelAt(mouse.x, mouse.y)
        }
        onReleased: mouse => {
            const control = held
            const owner = pressedOwner
            const track = pressedTrack, duration = pressedDuration
            const seek = control === "seek" ? root.scrubFraction(mouse.x, mouse.y, seekDown, seekOffset) : -1
            const level = control === "volume" && root.hasTopFader ? root.levelAt(mouse.x, mouse.y) : proposedVolume
            if (control === "seek") {
                if (root.seekEnabled && containsMouse && owner === root.playerOwner && track === root.seekTrack
                    && duration === root.seekDuration && seek >= 0) {
                    seekDraft = seek
                    root.seekRequested(owner, track, duration, seek)
                }
                clear()
                return
            }
            clear()
            if (!root.canAct(control)) return
            if (control === "volume") {
                if (owner === root.volumeOwner && containsMouse && (!root.rotary || Math.abs(level-volumeStart) > .001))
                    root.volumeRequested(owner, level)
                return
            }
            if (owner !== root.playerOwner || root.hit(mouse.x, mouse.y) !== control) return
            if (control === "next") root.nextRequested(owner)
            else if (control === "previous") root.previousRequested(owner)
            else if (control === "stop") root.stopRequested(owner)
            else root.toggleRequested(owner)
        }
        onCanceled: clear()
        onWheel: event => {
            const control = root.hit(event.x, event.y)
            event.accepted = control === "volume" && root.canAct(control) && event.angleDelta.y !== 0
            if (event.accepted)
                root.volumeRequested(root.volumeOwner, Math.min(1, Math.max(0, root.volume + 0.05 * Math.sign(event.angleDelta.y))))
        }
    }
}
