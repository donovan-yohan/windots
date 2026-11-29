from pathlib import Path
import json
import os
import sys
from time import monotonic

from PySide6.QtCore import QByteArray, QObject, QPoint, QUrl
from PySide6.QtGui import QGuiApplication, QInputDevice
from PySide6.QtQml import QQmlComponent, QQmlEngine
from PySide6.QtQuick import QQuickWindow
from PySide6.QtTest import QTest

root = Path(__file__).parent
source = Path(sys.argv[1]) if len(sys.argv) > 1 else root / 'Y70Widgets.qml'
source = source.resolve()
raw = source.read_text()
body = raw[raw.index('    component HomeSurface: Item {'):raw.index('\n    IpcHandler {')]
qml = '''pragma ComponentBehavior: Bound
import QtQuick
Window {
    id: window
    width: 682; height: 2560; visible: true
    color: "black"
    // Static fixture, not a capture of the live lamp.
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0; color: "#333147" }
            GradientStop { position: 0.60; color: "#533332" }
            GradientStop { position: 1; color: "#251825" }
        }
    }
    HomeSurface {
        id: canvas
        objectName: "surface"
        anchors.fill: parent
        palette: ({m3surface: "#282028", m3surfaceContainer: "#352732", m3surfaceContainerHigh: "#42313c",
            m3onSurface: "#fae9f1", m3onSurfaceVariant: "#d8c4d0", m3primary: "#ffb0ca",
            m3secondaryContainer: "#583643", m3onSecondaryContainer: "#ffe1ed"})
        typeface: "Helvetica Neue"; cornerRadius: 30; reducedMotion: false
    }
    Text {
        objectName: "clock-fixture"
        text: "02\\n22"
        font.pixelSize: 285; color: "#f7d8d2"; font.weight: Font.DemiBold
        horizontalAlignment: Text.AlignHCenter
        anchors.centerIn: parent
    }
''' + body + '\n}\n'
app = QGuiApplication([])
engine = QQmlEngine()
component = QQmlComponent(engine)
component.setData(QByteArray(qml.encode()), QUrl('file:///Y70PagerTest.qml'))
window = component.create()
assert isinstance(window, QQuickWindow), component.errorString()
assert QTest.qWaitForWindowExposed(window, 2500)
surface = window.findChild(QObject, 'surface')
clock = window.findChild(QObject, 'clock-fixture')
touch = QTest.createTouchDevice(QInputDevice.DeviceType.TouchScreen)
frames = []
frame_dir = Path(os.environ['Y70_FRAME_DIR']) if 'Y70_FRAME_DIR' in os.environ else None
if frame_dir:
    frame_dir.mkdir(exist_ok=False)

def get(key):
    return surface.property(key)

def frame():
    if not frame_dir:
        return
    name = frame_dir / f'{len(frames):04d}.jpg'
    elapsed = monotonic()
    assert window.grabWindow().scaledToHeight(960).save(str(name), 'JPEG', 89)
    frames.append({'path': str(name), 'time': elapsed, 'p': get('pageProgress')})

def input_at(action, x, y):
    seq = QTest.touchEvent(window, touch)
    getattr(seq, action)(0, QPoint(x,y), window)
    seq.commit()
    QTest.qWait(24)
    frame()

def move(x, y, dx, dy=0):
    for step in range(1, 13):
        input_at('move', x + round(dx * step/12), y + round(dy * step/12))

def settle():
    for _ in range(12):
        QTest.qWait(22)
        frame()

def drag(x,y,dx,dy=0):
    input_at('press',x,y)
    move(x,y,dx,dy)
    input_at('release',x+dx,y+dy)
    settle()

def page(position, label):
    assert get('dashboard') == bool(position), (label,'dash',get('dashboard'))
    assert get('pageProgress') == position, (label,'progress',get('pageProgress'))
    print('PASS', label, flush=True)

# Fail the predecessor on the changed gesture before checking the new slot.
drag(90, 1560, 327)
page(0, '327px is under half: clock returns')
slot = get('clockSlot')
assert slot is not None, 'Missing actual clock page slot'
clock.setParentItem(slot)
QTest.qWait(65)
assert not get('dashboard')
background = window.grabWindow().pixelColor(10, 1920).name()
frame()
input_at('press', 95, 1510)
move(95,1510,327)
assert .47 < get('pageProgress') < .49
assert abs(get('clockX') - 327) < 1 and abs(get('dashboardX') + 355) < 1
assert window.grabWindow().pixelColor(10, 1920).name() == background
print('PASS mid-drag adjacent pages; backdrop pixel stays fixed', flush=True)
input_at('release',422,1510)
settle()
page(0, 'short swipe visibly springs back')
QTest.qWait(350)
frame()
drag(95,1510,341)
page(0, 'exact midpoint keeps the starting page')
drag(95,1510,363)
page(1, 'over half opens the dashboard')
assert get('clockX') == 682 and get('dashboardX') == 0
assert window.grabWindow().pixelColor(10, 1920).name() == background
print('PASS settled dashboard stays transparent', flush=True)
frame()
QTest.qWait(400)
frame()
drag(550,1740,-329)
page(1, 'under half going back stays on the dashboard')
drag(550,1740,-341)
page(1, 'exact midpoint keeps the dashboard when going back')
lights = list(get('demoLights').toVariant())
drag(476,531,-371)
page(0, 'over-half swipe starting on a tile returns without activating it')
assert list(get('demoLights').toVariant()) == lights
frame()
if frame_dir:
    QTest.qWait(420)
    frame()
    (frame_dir / 'frames.json').write_text(json.dumps(frames))
else:
    drag(165, 1200, 0, 430)
    assert get('agendaDepth') == 430 and not get('dashboard')
    drag(335, 407, 0, -315)
    assert get('agendaDepth') == 0 and get('clockX') == 0
    drag(95, 1500, 385)
    drag(175, 180, 0, 440)
    assert get('agendaDepth') == 440 and get('dashboard')
    drag(340, 416, 0, -335)
    assert get('agendaDepth') == 0 and get('dashboard')
    print('PASS agenda opens from either background and closes onto the same page', flush=True)
