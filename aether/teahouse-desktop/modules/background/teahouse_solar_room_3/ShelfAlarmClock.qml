import QtQuick
import "ClockRegistration.js" as Clock

// The host owns time. This paint-only component is registered to the fixed Blender glass plane.
Item {
    id: root
    required property date clockTime
    readonly property string faceText: isNaN(clockTime.getTime()) ? "" : Qt.formatDateTime(clockTime, "hh:mm")
    readonly property var quad: Clock.data.corners
    readonly property real x0: Math.min(...quad.map(point => point[0]))
    readonly property real y0: Math.min(...quad.map(point => point[1]))
    readonly property real x1: Math.max(...quad.map(point => point[0]))
    readonly property real y1: Math.max(...quad.map(point => point[1]))

    // Inverse-depth correction: interpolation across an angled glass face is projective, not bilinear.
    function mapGlass(u, v) {
        const [p0, p1, p2, p3] = quad
        const dx1 = p1[0] - p2[0], dx2 = p3[0] - p2[0]
        const dy1 = p1[1] - p2[1], dy2 = p3[1] - p2[1]
        const sx = p0[0] - p1[0] + p2[0] - p3[0], sy = p0[1] - p1[1] + p2[1] - p3[1]
        const det = dx1 * dy2 - dx2 * dy1
        const g = (sx * dy2 - dx2 * sy) / det, h = (dx1 * sy - sx * dy1) / det
        const z = 1 + g * u + h * v
        const x = (p0[0] + ((1 + g) * p1[0] - p0[0]) * u + ((1 + h) * p3[0] - p0[0]) * v) / z
        const y = (p0[1] + ((1 + g) * p1[1] - p0[1]) * u + ((1 + h) * p3[1] - p0[1]) * v) / z
        return Qt.point((x - x0) * width / 1600, (y - y0) * height / 900)
    }

    Canvas {
        id: ink
        objectName: "shelfClockInk"
        x: root.x0 * root.width / 1600
        y: root.y0 * root.height / 900
        width: (root.x1 - root.x0) * root.width / 1600
        height: (root.y1 - root.y0) * root.height / 900
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onAvailableChanged: if (available) requestPaint()
        Connections { target: root; function onFaceTextChanged() { ink.requestPaint() } }

        function segment(ctx, points, offset, enabled) {
            ctx.fillStyle = enabled ? "#ffd28c" : "#342c22"
            ctx.beginPath()
            for (let i = 0; i < points.length; ++i) {
                const p = root.mapGlass(points[i][0] + offset, points[i][1])
                if (i === 0) ctx.moveTo(p.x, p.y)
                else ctx.lineTo(p.x, p.y)
            }
            ctx.closePath()
            ctx.fill()
        }

        onPaint: {
            const ctx = getContext("2d")
            ctx.clearRect(0, 0, width, height)
            const text = root.faceText
            if (!/^\d\d:\d\d$/.test(text)) return
            const digits = text.replace(":", "")
            for (let i = 0; i < 4; ++i) {
                const active = Clock.data.digits[Number(digits[i])]
                for (const name of "abcdefg")
                    segment(ctx, Clock.data.segments[name], Clock.data.origin[i], active.includes(name))
            }
            segment(ctx, Clock.data.segments.upper, 0, true)
            segment(ctx, Clock.data.segments.lower, 0, true)
        }
    }
}
