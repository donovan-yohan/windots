pragma Singleton
import QtQuick
import Quickshell.Io
import qs.services as Services

QtObject {
    id: clock
    readonly property var weather: Services.Weather.cc
    property double observedAt: 0
    property date now: new Date()
    property int overrideSlot: -1
    property double until: 0
    readonly property bool fresh: !!weather && observedAt > 0 && now.getTime() >= observedAt
        && now.getTime()-observedAt < 7200000
    readonly property int minute: now.getHours()*60+now.getMinutes()
    readonly property int rise: fresh ? solar(weather.sunrise) : -1
    readonly property int set: fresh ? solar(weather.sunset) : -1
    readonly property bool solarValid: rise >= 0 && set > rise
    readonly property int slot: overrideSlot >= 0 ? overrideSlot : !solarValid
        ? (minute < 420 || minute >= 1140 ? 3 : minute < 480 ? 0 : minute >= 1050 ? 2 : 1)
        : (minute < rise-12 || minute > set+20 ? 3 : minute < rise+54 ? 0 : minute > set-55 ? 2 : 1)
    readonly property real sunsetProgress: overrideSlot === 2 ? .55 : Math.max(0,Math.min(1,(minute-(solarValid ? set-55 : 1050))/75))
    onWeatherChanged: observedAt = weather ? Date.now() : 0
    Component.onCompleted: observedAt = weather ? Date.now() : 0
    function solar(value: var): int {
        if (typeof value !== "string") return -1
        const p = /^(\d{4})-(\d{2})-(\d{2})[T ](\d{2}):(\d{2})$/.exec(value)
        if (!p || Number(p[1]) !== now.getFullYear() || Number(p[2]) !== now.getMonth()+1 || Number(p[3]) !== now.getDate()
            || Number(p[4]) > 23 || Number(p[5]) > 59) return -1
        return Number(p[4])*60 + Number(p[5])
    }
    readonly property Timer ticker: Timer {
        interval: clock.overrideSlot >= 0 ? 500 : 10000
        running: true
        repeat: true
        onTriggered: {
            clock.now = new Date()
            if (clock.overrideSlot >= 0 && clock.now.getTime() >= clock.until) clock.overrideSlot = -1
        }
    }
    readonly property IpcHandler ipc: IpcHandler {
        target: "teahouseSky"
        function status(): string { return JSON.stringify({slot:clock.slot, preview:clock.overrideSlot>=0, solar:clock.solarValid}) }
        function preview(slot: int): string {
            if (slot < -1 || slot > 3) return "refused"
            clock.until = Date.now()+30000
            clock.overrideSlot = slot
            return "ok"
        }
    }
}
