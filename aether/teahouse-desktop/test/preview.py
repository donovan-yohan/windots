"""Run the local Qt widget preview, or drive and capture it with QtTest."""
import argparse
import json
import math
from pathlib import Path
import sys
import time

from PySide6.QtCore import QObject, QPoint, QRect, Qt, QUrl, Property, Signal
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlApplicationEngine, QJSValue
from PySide6.QtQuick import QQuickItem
from PySide6.QtTest import QTest


class DeferredPlayer(QObject):
    positionChanged = Signal()
    lengthChanged = Signal()
    positionSupportedChanged = Signal()
    lengthSupportedChanged = Signal()
    isPlayingChanged = Signal()
    uniqueIdChanged = Signal()
    canSeekChanged = Signal()

    def __init__(self, position=45):
        super().__init__()
        self.published = position
        self.requests = []
        self.identity = 0
        self.allowed = True

    position = Property(float, lambda self: self.published, lambda self, seconds: self.requests.append(seconds), notify=positionChanged)
    length = Property(float, lambda self: 180, notify=lengthChanged)
    positionSupported = Property(bool, lambda self: True, notify=positionSupportedChanged)
    lengthSupported = Property(bool, lambda self: True, notify=lengthSupportedChanged)
    isPlaying = Property(bool, lambda self: False, notify=isPlayingChanged)
    uniqueId = Property(int, lambda self: self.identity, notify=uniqueIdChanged)
    canSeek = Property(bool, lambda self: self.allowed, notify=canSeekChanged)

    def publish(self, seconds):
        self.published = seconds
        self.positionChanged.emit()

    def new_track(self, identity, position):
        self.identity = identity
        self.published = position
        self.uniqueIdChanged.emit()

    def allow_seek(self, allowed):
        self.allowed = allowed
        self.canSeekChanged.emit()


def verify(window, folder, capture):
    table = window.findChild(QQuickItem, 'turntable')
    frame = window.findChild(QQuickItem, 'canvas')
    assert table is not None and frame is not None
    data = json.loads((folder / 'Scene.js').read_text().split('const data = ', 1)[1])
    points = data['points']
    rotary = data.get('rotary', False)
    top = data.get('topFader')
    outer, inner = data['arm']['grooveRadii']
    def wait(ms=120):
        QTest.qWait(ms)

    def settled(getter, expected, timeout=1.4):
        deadline = time.monotonic() + timeout
        while abs(getter() - expected) >= .02 and time.monotonic() < deadline:
            wait(30)
        assert abs(getter() - expected) < .02, (getter(), expected)

    def point(key):
        p = points[key]
        if key == 'rail':
            p = [p[0][0] + .27 * (p[1][0] - p[0][0]), p[0][1] + 2]
        return pixel(*p)

    def pixel(x, y):
        return QPoint(round(frame.x() + x * frame.width() / 1600), round(frame.y() + y * frame.height() / 900))

    def hit(p):
        result = table.hit(float(p.x() - frame.x() - table.x()), float(p.y() - frame.y() - table.y()))
        return result.toString() if isinstance(result, QJSValue) else result

    def click(p):
        QTest.mouseClick(window, Qt.MouseButton.LeftButton, Qt.KeyboardModifier.NoModifier, p)
        wait()

    def press(p):
        QTest.mousePress(window, Qt.MouseButton.LeftButton, Qt.KeyboardModifier.NoModifier, p)
        wait()

    def release(p):
        QTest.mouseRelease(window, Qt.MouseButton.LeftButton, Qt.KeyboardModifier.NoModifier, p)
        wait()

    def still(name):
        im = window.grabWindow()
        assert not im.isNull(), name
        if capture:
            assert im.save(str(capture / f'{name}.png')), name
        return im

    def await_paint(reference, name, equal=False):
        def label_area(image):
            dpr = image.devicePixelRatio()
            x,y = points['record']
            a, b = pixel(x-70, y-24), pixel(x+75, y+26)
            return image.copy(QRect(round(a.x()*dpr), round(a.y()*dpr),
                               round((b.x()-a.x())*dpr), round((b.y()-a.y())*dpr)))

        deadline = time.monotonic() + 1.8
        target = label_area(reference)
        while time.monotonic() < deadline:
            image = window.grabWindow()
            if (label_area(image) == target) == equal:
                return still(name)
            wait(65)
        raise AssertionError(f'Paint did not settle: {name}')

    wait(650)
    original = still('01-idle')
    print('NATIVE_FRAME', original.width(), original.height(), flush=True)
    if data.get('readout'):
        owner = window.property('timelineOwner')
        if data.get('bambooDeck'):
            assert table.property('displayFont') == 'Doto', table.property('displayFont')
        assert table.property('displayLit') and table.property('displayTime') == '0:00 / 3:00'
        polygon = data['readout']['corners']
        a = pixel(min(p[0] for p in polygon), min(p[1] for p in polygon))
        b = pixel(max(p[0] for p in polygon), max(p[1] for p in polygon))
        dpr = original.devicePixelRatio()
        rect = QRect(round(a.x()*dpr), round(a.y()*dpr), round((b.x()-a.x())*dpr), round((b.y()-a.y())*dpr))
        window.setProperty('timelineOwner', None)
        assert not table.property('displayLit') and not table.property('displayTime')
        wait(275)
        off = still('readout-off')
        lit = original.copy(rect); dark = off.copy(rect)
        changed = sum(1 for y in range(lit.height()) for x in range(lit.width())
                      if lit.pixelColor(x,y).red() > dark.pixelColor(x,y).red()+60)
        assert changed > 100, changed
        assert hit(pixel(sum(p[0] for p in polygon)/4, sum(p[1] for p in polygon)/4)) in ('',None)
        title = window.property('demoTitle')
        if data.get('bambooDeck'):
            window.setProperty('demoTitle', 'H')
        window.setProperty('timelineOwner', owner)
        wait(275)
        assert table.property('displayLit')
        if data.get('bambooDeck'):
            witness = still('readout-single-glyph').copy(rect)
            ink = [(x, y) for y in range(rect.height()//2) for x in range(rect.width())
                   if witness.pixelColor(x, y).red() > dark.pixelColor(x, y).red() + 45]
            assert ink, 'No title ink in mounted readout'
            xs, ys = zip(*ink)
            width, height = max(xs)-min(xs)+1, max(ys)-min(ys)+1
            print('READOUT_GLYPH_PX', width, height, flush=True)
            assert height >= 8 and .40 <= width/height <= 1.40, ('Distorted readout glyph', width, height)
            window.setProperty('demoTitle', title)
            wait(275)
            original = still('readout-restored')
        print('READOUT_NATIVE_OK lens lights locally, unlit without owner, no picking', changed, flush=True)
    if data.get('vinylFinish'):
        assert table.property('useVinylFinish')
        assert {m['material'] for m in data['meshes']['record']} == {'VinylCharcoal'}
        table.setProperty('useVinylFinish', False)
        wait(250)
        assert still('01b-standard-vinyl') != original
        table.setProperty('useVinylFinish', True)
        wait(250)
        assert still('01c-vinyl-restored') == original
        print('VINYL_FINISH_OK single body material, live shader on/off/replay', flush=True)
    roles = {'record': 'record', 'toggle': 'toggle', 'previous': 'previous', 'next': 'next'}
    roles.update({'stop': 'stop', 'volume': 'volume'} if rotary else {'volume' if top else 'rail': 'volume'})
    pivot = table.projectedPivot('record')
    print('NATIVE_PICK', table.x(), table.y(), table.width(), table.height(), pivot,
          {key: hit(point(key)) for key in roles}, flush=True)
    for key, name in roles.items():
        assert hit(point(key)) == name, (key, hit(point(key)))

    assert math.dist((pivot.x() + table.x() + frame.x(), pivot.y() + table.y() + frame.y()), [point('record').x(), point('record').y()]) < 1
    blank = pixel(data['crop'][0]+2, data['crop'][1]+2) if top else pixel(944, 604)
    assert hit(blank) == ''
    click(pixel(800, 450))
    click(blank)
    assert window.property('toggles') == 0
    press(point('toggle'))
    assert table.property('heldControl') == 'toggle'
    settled(lambda: table.property('buttonTravel'), -.36 if rotary else -.22 if top else -.75)
    pressed = still('02-button-down')
    assert pressed != original
    release(point('toggle'))
    assert window.property('toggles') == 1 and window.property('playing'), (window.size(), hit(point('toggle')), window.property('toggles'))
    if top:
        assert table.property('pauseMarkVisible') and hit(point('toggle')) == 'toggle'
    settled(lambda: table.property('buttonTravel'), 0)
    a = table.property('spinDegrees')
    spinning = still('03-playing')
    wait(270)
    assert abs(a - table.property('spinDegrees')) > 15
    assert still('04-playing-later') != spinning
    click(point('toggle' if top else 'record'))
    assert window.property('toggles') == 2 and not window.property('playing')
    if top:
        assert not table.property('pauseMarkVisible')
    a = table.property('spinDegrees')
    paused = still('05-paused')
    wait(230)
    assert table.property('spinDegrees') == a
    assert still('06-paused-later') == paused
    click(point('next'))
    assert window.property('skips') == 1 and window.property('track') == 1
    await_paint(paused, '07-next-cover')
    click(point('previous'))
    assert window.property('rewinds') == 1 and window.property('track') == 0
    await_paint(paused, '08-previous-cover', equal=True)
    rail = point('volume' if rotary or top else 'rail')
    if top:
        start, end = (pixel(*p) for p in points['rail'])
        assert hit(start) == hit(end) == 'volume'
        assert 'stop' not in points and 'stop' not in data['meshes']
        assert 0 < end.x()-start.x() and abs(end.y()-start.y()) < 25
    else:
        end = QPoint(rail.x()+round(table.width()*.12) if rotary else pixel(points['rail'][1][0] - 8, 0).x(), rail.y())
    if rotary:
        click(point('stop'))
        assert window.property('stops') == 1 and not window.property('playing')
        click(rail)
        assert window.property('volumeChanges') == 0
    knob_angle = table.property('volumeAngle')
    press(rail)
    assert table.property('heldControl') == 'volume'
    QTest.mouseMove(window, end)
    wait()
    assert window.property('volumeChanges') == 0
    if rotary:
        assert table.property('volumeAngle') < knob_angle - 40
    elif top:
        assert abs(table.property('faderPosition').x() - top[1][0]) < .35 and knob_angle == table.property('volumeAngle') == 0
    else:
        assert table.property('faderPosition').x() > 59
    still('09-volume-drag')
    release(end)
    assert window.property('volumeChanges') == 1 and .93 < window.property('volume') <= 1
    if top:
        click(start)
        assert window.property('volumeChanges') == 2 and window.property('volume') < .025
        assert abs(table.property('faderPosition').x() - top[0][0]) < .35
        press(start)
        QTest.mouseMove(window, end)
        wait()
        assert table.property('heldControl') == 'volume'
        window.replaceAudio()
        release(end)
        assert window.property('volumeChanges') == 2 and table.property('heldControl') == ''
        assert abs(table.property('faderPosition').x() - top[0][0]) < .35
        # Record still toggles independently of the new deck button.
        click(point('record'))
        click(point('record'))
        assert window.property('toggles') == 4 and not window.property('playing')
        print('TOP_CONTROLS_NATIVE_OK pause glyph, no stop, fader endpoints/drag/click, retired audio owner', flush=True)
    press(point('next'))
    window.replacePlayer()
    release(point('next'))
    assert window.property('skips') == 1
    press(point('next'))
    release(blank)
    assert window.property('skips') == 1
    present = still('09b-nonmissing')
    window.setProperty('alternateCover', QUrl.fromLocalFile(str(folder / 'not-present.png')))
    await_paint(present, '10-no-art')
    window.setProperty('alternateCover', QUrl())
    await_paint(present, '11-restored-art', equal=True)
    table.setProperty('reduceMotion', True)
    wait(250)
    lead_in = still('needle-00')
    for seconds, p, label in ((90, .5, 'needle-50'), (180, 1, 'needle-100'), (45, .25, 'needle-seek-back')):
        window.setProperty('elapsed', seconds)
        assert abs(window.property('needleProgress') - p) < 1e-6
        wanted = outer + (inner - outer) * p
        assert abs(table.stylusRadius() - wanted) < .02, (table.stylusRadius(), wanted)
        wait(200)
        assert still(label) != lead_in
    angle = table.property('stylusAngle')
    wait(450)
    assert table.property('stylusAngle') == angle
    if data.get('needleSeek'):
        def mounted(p):
            return QPoint(round(frame.x()+table.x()+p.x()), round(frame.y()+table.y()+p.y()))

        def groove(fraction):
            return mounted(table.projectedGroove(fraction))

        def grip():
            return mounted(table.projectedNeedle())

        assert table.property('seekEnabled') and hit(grip()) == 'seek'
        assert all(hit(groove(f)) == 'seek' for f in (-.012, .5, 1.012))
        click(groove(-.012))
        assert window.property('elapsed') == 0 and window.property('seeks') == 1
        click(groove(1.012))
        assert window.property('elapsed') == 180 and window.property('seeks') == 2
        press(grip())
        assert table.property('heldControl') == 'seek' and abs(table.stylusRadius()-inner) < .02
        QTest.mouseMove(window, groove(.37)); wait()
        assert window.property('elapsed') == 180 and window.property('seeks') == 2
        assert abs(table.stylusRadius() - (outer + .37*(inner-outer))) < .5
        still('needle-scrub-preview')
        release(groove(.37))
        assert window.property('seeks') == 3 and abs(window.property('elapsed') / 180 - .37) < .012
        press(grip())
        QTest.mouseMove(window, groove(.80)); wait()
        assert table.property('heldControl') == 'seek'
        window.setProperty('trackIdentity', 1)
        window.setProperty('trackIdentity', 0)
        assert table.property('heldControl') == ''
        release(groove(.80))
        assert window.property('seeks') == 3
        window.setProperty('seekAllowed', False)
        click(grip())
        click(groove(.5))
        assert window.property('seeks') == 3 and window.property('toggles') == 4
        window.setProperty('seekAllowed', True)
        click(groove(.5))
        assert window.property('seeks') == 4 and abs(window.property('elapsed') - 90) < 2
        window.setProperty('elapsed', 45)
        press(grip())
        window.setProperty('duration', 0)
        release(groove(.8))
        assert window.property('seeks') == 4 and table.property('heldControl') == ''
        window.setProperty('duration', 180)
        print('RADIAL_SEEK_OK exact outer/inner endpoints, headshell drag/preview, single release, stale track and disabled-player refusal', flush=True)
    window.setProperty('hasDuration', False)
    assert window.property('needleProgress') == -1 and abs(table.stylusRadius() - outer) < .02
    window.setProperty('hasDuration', True)
    assert window.property('needleProgress') == .25
    window.setProperty('timelineOwner', None)
    window.setProperty('elapsed', 135)
    assert window.property('needleProgress') == -1 and abs(table.stylusRadius() - outer) < .02
    print('NEEDLE_OK lead-in, midpoint, run-out, backward seek, pause, missing duration, retired player', flush=True)
    if data.get('needleSeek'):
        table.setProperty('reduceMotion', False)
        player = DeferredPlayer()
        window.setProperty('timelineOwner', player)
        def radius_at(seconds):
            return outer + (inner - outer) * seconds / 180

        settled(table.stylusRadius, radius_at(45))
        wanted = groove(.68)
        press(grip())
        QTest.mouseMove(window, wanted)
        wait()
        dropped = table.stylusRadius()
        assert abs(dropped - (outer + .68*(inner-outer))) < .5 and not player.requests
        still('needle-handoff-drag')
        release(wanted)
        assert len(player.requests) == 1 and player.published == 45 and window.property('needleProgress') == .25
        if data.get('readout'):
            assert table.property('displayTime') == '0:45 / 3:00'
        assert abs(table.stylusRadius() - dropped) < .02, ('needle release jumped back', dropped, table.stylusRadius())
        still('needle-handoff-pending')
        player.publish(46)
        wait(80)
        assert abs(table.stylusRadius() - dropped) < .02, 'stale position moved the needle'
        player.publish(player.requests[-1])
        wait(80)
        assert abs(table.stylusRadius() - dropped) < .02, 'confirming seek moved the needle'
        still('needle-handoff-confirmed')

        click(groove(.29))
        click(groove(.82))
        assert len(player.requests) == 3
        newest = radius_at(player.requests[-1])
        player.publish(player.requests[-2])
        wait(80)
        assert abs(table.stylusRadius() - newest) < .02, 'older seek displaced the latest drop'
        player.publish(player.requests[-1])
        player.publish(player.requests[-1] + .25)
        assert abs(table.stylusRadius() - radius_at(player.published)) < .02, 'normal position was eased'

        click(groove(.34))
        assert len(player.requests) == 4
        pending = radius_at(player.requests[-1])
        wait(850)
        assert abs(table.stylusRadius() - pending) < .02
        settled(table.stylusRadius, radius_at(player.published), timeout=2.0)
        print('NEEDLE_HANDOFF_OK delayed confirmation, quiet stale samples, newest request, timeout', flush=True)

        click(groove(.42))
        assert len(player.requests) == 5
        pending = radius_at(player.requests[-1])
        player.new_track(1, 0)
        assert abs(table.stylusRadius() - pending) < .02, 'track transition snapped'
        radii = []
        start = time.monotonic()
        for frame_no in range(20):
            radii.append(table.stylusRadius())
            wait(max(0, round((start + (frame_no + 1) / 50 - time.monotonic()) * 1000)))
        assert all(a <= b + .02 for a, b in zip(radii, radii[1:])), radii
        assert sum(pending + .08 < radius < outer - .08 for radius in radii) >= 2, radii
        assert abs(radii[-1] - outer) < .02, radii
        player.new_track(0, 3)
        settled(table.stylusRadius, radius_at(3))
        click(groove(.52))
        player.allow_seek(False)
        settled(table.stylusRadius, radius_at(3))
        player.allow_seek(True)
        assert len(player.requests) == 6 and abs(table.stylusRadius() - radius_at(3)) < .02

        click(groove(.52))
        replacement = DeferredPlayer(36)
        window.setProperty('timelineOwner', replacement)
        settled(table.stylusRadius, radius_at(36))
        player.publish(player.requests[-1])
        assert abs(table.stylusRadius() - radius_at(36)) < .02, 'retired player moved the needle'
        table.setProperty('reduceMotion', True)
        replacement.new_track(1, 160)
        assert abs(table.stylusRadius() - radius_at(160)) < .02, 'reduced motion did not snap'
        print('NEEDLE_EASE_OK monotonic track transition, immediate clock tick, owner and capability retirement, reduced motion', radii, flush=True)
    # Inspect actual current pixels separately from the full-screen wallpaper.
    window.setProperty('showPlate', False)
    wait()
    still('12-overlay-only')
    print('WIDGET_NATIVE_OK projection, 3D picking, press/release, spin/pause, cover swap, volume drag, stale-owner cancel', flush=True)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--verify', action='store_true')
    parser.add_argument('--capture', type=Path)
    args = parser.parse_args()
    if args.capture:
        args.capture.mkdir(parents=True, exist_ok=True)
    app = QGuiApplication([sys.argv[0]])
    errors = []
    engine = QQmlApplicationEngine()
    engine.warnings.connect(lambda warnings: errors.extend(w.toString() for w in warnings))
    folder = Path(__file__).resolve().parent
    engine.load(QUrl.fromLocalFile(str(folder / 'Preview.qml')))
    assert len(engine.rootObjects()) == 1, errors
    window = engine.rootObjects()[0]
    if args.verify:
        verify(window, folder, args.capture)
        relevant = [error for error in errors if 'not-present.png' not in error]
        assert not relevant, relevant
    else:
        sys.exit(app.exec())


if __name__ == '__main__':
    main()
