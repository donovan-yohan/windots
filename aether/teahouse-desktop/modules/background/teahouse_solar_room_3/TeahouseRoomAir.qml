pragma ComponentBehavior: Bound
import QtQuick
import "SunsetDust.js" as Dust

Item {
    id: air
    property real sun: 0
    property real lamp: 0
    property real time: 0
    readonly property bool ticking: visible && (sun > .003 || lamp > .003)
    Timer { interval: 42; running: air.ticking; repeat: true; onTriggered: air.time+=.042 }
    Repeater {
        model: air.ticking && air.sun>.003 ? Dust.tracks : []
        delegate: Rectangle {
            required property var modelData
            readonly property real phase: (air.time/modelData.period+modelData.phase)%1
            readonly property real frame: phase*modelData.path.length
            readonly property int index0: Math.floor(frame)
            readonly property var a: modelData.path[index0]
            readonly property var b: modelData.path[(index0+1)%modelData.path.length]
            readonly property real part: frame-index0
            x: (a[0]+(b[0]-a[0])*part)*air.width-width/2
            y: (a[1]+(b[1]-a[1])*part)*air.height-height/2
            width: modelData.radius*2*air.width/1600
            height: width
            radius: width*.5
            antialiasing: true
            color: "#ffe4bc"
            opacity: air.sun*.42*(a[2]+(b[2]-a[2])*part)
        }
    }
    Repeater {
        model: air.ticking && air.lamp>.003 ? 9 : 0
        delegate: Rectangle {
            required property int index
            readonly property real t: (air.time/(9+index*.8)+index*.618)%1
            // Around the shade and above its real pool; never over the deck.
            x: (.235+index%4*.032+.018*Math.sin(t*6.283+index))*air.width
            y: (.53+.071*t+(index%3)*.028)*air.height
            width: (1.25+index%3*.35)*air.width/1600
            height: width
            radius: width*.5
            color: "#ffd39a"
            opacity: air.lamp*.36*Math.pow(Math.sin(t*Math.PI),2)
            antialiasing: true
        }
    }
}
