"""Exercise the actual overlay installer and (with --qt) native QML bindings.

Pass the pinned Aether Colours.qml and stock Background.qml from its WorkspaceAppearance revision.
"""

import argparse
import hashlib
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import time

HERE = Path(__file__).resolve().parent
ART = HERE.parents[1] / 'teahouse-desktop'
SLOT = Path('modules/background/teahouse_solar_clock_3')


def invoke(script, shell, *args, failure=None):
    result = subprocess.run([sys.executable, '-B', str(script), '--shell', str(shell), *args],
                            capture_output=True, text=True)
    if failure:
        assert result.returncode == 1 and failure in result.stderr, result
    else:
        assert result.returncode == 0, result
    return result.stdout


def snapshot(root):
    return {p.relative_to(root): p.read_bytes() for p in root.rglob('*') if p.is_file()}


def install_fixture(shell, colours, background):
    stock = background.read_bytes()
    target = shell / 'modules/background/Background.qml'
    target.parent.mkdir(parents=True)
    target.write_bytes(stock)
    colour = shell / 'services/Colours.qml'
    colour.parent.mkdir()
    colour.write_bytes(colours.read_bytes().replace(b'\r\n', b'\n').replace(b'\n', b'\r\n'))
    invoke(ART / 'restore.py', shell, '--apply')
    profile = shell / 'workspace-appearance.json'
    profile.write_bytes(b'workspace profile sentinel, not an input to the solar overlay\n')
    scheme = shell / 'scheme.json'
    scheme.write_bytes(b'manual scheme sentinel, not an input to the installer\n')
    before = snapshot(shell)
    installer = HERE / 'install.py'
    assert 'compatible' in invoke(installer, shell)
    assert snapshot(shell) == before
    relative = colour.relative_to(shell)
    colour.write_bytes(before[relative] + b'// local change\r\n')
    refused = snapshot(shell)
    invoke(installer, shell, '--mode', 'apply', failure='locally edited QML')
    assert snapshot(shell) == refused
    colour.write_bytes(before[relative])
    invoke(installer, shell, '--mode', 'apply')
    installed = snapshot(shell)
    assert sorted(str(p) for p in before.keys() | installed.keys() if before.get(p) != installed.get(p)) == sorted([
        str(SLOT / 'TeahouseSkyClock.qml'), str(SLOT / 'WindotsSolarSchedule.js'),
        'services/Colours.qml', 'services/WindotsSolarPalettes.js'])
    assert b'\r\n' in installed[relative] and b'\n' not in installed[relative].replace(b'\r\n', b'')
    assert 'installed' in invoke(installer, shell)
    invoke(installer, shell, '--mode', 'apply')
    assert snapshot(shell) == installed
    schedule = shell / SLOT / 'WindotsSolarSchedule.js'
    schedule.write_bytes(installed[schedule.relative_to(shell)] + b'// local edit\n')
    held = snapshot(shell)
    invoke(installer, shell, '--mode', 'undo', failure='different local asset')
    assert snapshot(shell) == held
    schedule.write_bytes(installed[schedule.relative_to(shell)])
    invoke(installer, shell, '--mode', 'undo')
    assert snapshot(shell) == before
    assert 'Check OK: 0 missing assets' in invoke(ART / 'restore.py', shell)
    invoke(installer, shell, '--mode', 'apply')
    assert snapshot(shell) == installed
    custom_mount = target.read_bytes() + b'\n// An independently reviewed local desktop route.\n'
    target.write_bytes(custom_mount)
    invoke(installer, shell, failure='Restore the pinned WorkspaceAppearance Teahouse mount')
    wanted = hashlib.sha256(custom_mount).hexdigest()
    assert 'installed' in invoke(installer, shell, '--reviewed-background', wanted)
    assert target.read_bytes() == custom_mount
    print('PASS: check, scoped exact install, reapply, local-edit refusal, byte-exact undo, art restore compatibility')


def qt_fixture(shell, imports):
    from PySide6.QtCore import QUrl, qVersion
    from PySide6.QtGui import QGuiApplication
    from PySide6.QtQuick import QQuickView

    q = 'import QtQuick\n'
    singleton = 'pragma Singleton\n' + q

    def module(name, definitions):
        path = imports / name.replace('.', '/')
        path.mkdir(parents=True, exist_ok=True)
        rows = [f'module {name}']
        for key, qml in definitions.items():
            prefix = 'singleton ' if qml.startswith('pragma Singleton') else ''
            rows.append(f'{prefix}{key} 1.0 {key}.qml')
            if qml:
                (path / f'{key}.qml').write_text(qml, encoding='utf-8')
        (path / 'qmldir').write_text('\n'.join(rows) + '\n', encoding='utf-8')

    module('Quickshell', {
        'Singleton': q + 'QtObject { default property list<QtObject> objects }',
        'Quickshell': singleton + 'QtObject { function env(name) { return name === "LOCALAPPDATA" ? "C:/Fixture" : ""; } }',
    })
    module('TestInputs', {'Inputs': singleton + 'QtObject { property string location; property string schemeText }'})
    module('Quickshell.Io', {
        'FileView': q + '''import TestInputs
        QtObject {
            property string path; property bool watchChanges; property bool printErrors
            signal loaded(); signal loadFailed(); signal fileChanged()
            function text() { return path.endsWith("solar-location.txt") ? Inputs.location : Inputs.schemeText; }
            function reload() { if (text()) loaded(); else loadFailed(); }
            readonly property Connections inputs: Connections {
                target: Inputs
                function onLocationChanged() { if (path.endsWith("solar-location.txt")) fileChanged(); }
                function onSchemeTextChanged() { if (path.endsWith("scheme.json")) fileChanged(); }
            }
            Component.onCompleted: Qt.callLater(reload)
        }''',
        'IpcHandler': q + 'QtObject { property string target }',
    })
    module('Caelestia.Config', {'Tokens': singleton + '''QtObject {
        readonly property var transparency: ({enabled:false, base:1, layers:1})
        readonly property var anim: ({durations:{expressiveSlowEffects:0}})
    }'''})
    module('Caelestia.Images', {'ImageAnalyser': q + 'QtObject { property var source; property real luminance: 0 }'})
    module('qs.utils', {'Paths': singleton + 'QtObject { property string state: "C:/fixture-state" }'})
    module('qs.services', {
        'Weather': singleton + 'QtObject { property var cc: null }',
        'Wallpapers': singleton + 'QtObject { property string current: "" }',
        'Hypr': singleton + '''QtObject {
           signal configReloaded(); property bool usingLua: false
           readonly property QtObject extras: QtObject { function batchMessage(args) {} }
        }''',
        'Time': singleton + 'QtObject { property date date: new Date() }',
        'Players': singleton + 'QtObject { property var active: null }',
        'Audio': singleton + 'QtObject { property var sink: null; property real volume: .5 }',
        'Colours': 'pragma Singleton',
    })
    # Mount the patched Aether service at its real module path. The relative clock import
    # and the Teahouse consumer must resolve to the very same singleton.
    services = imports / 'qs/services'
    for name in ('Colours.qml', 'WindotsSolarPalettes.js'):
        (services / name).write_bytes((shell / 'services' / name).read_bytes())
    (imports / 'qs/modules').symlink_to(shell / 'modules', target_is_directory=True)
    # Use one canonical URL for all QML consumers (Qt keys singletons by URL, not inode).
    fixture_file = imports / 'qs/Fixture.qml'
    fixture_file.write_text('''import QtQuick
import qs.services
import TestInputs
import "modules/background/teahouse_solar_clock_3" as Solar
import "modules/background/teahouse_solar_room_3" as Room

Item {
    id: fixture
    width: 800; height: 450
    property string location: ""
    property string schemeText: ''
    property string weatherSunrise: ""
    property string weatherSunset: ""
    onLocationChanged: Inputs.location = location
    onSchemeTextChanged: Inputs.schemeText = schemeText
    readonly property int lightSlot: Solar.TeahouseSkyClock.slot
    readonly property int lampSlot: Solar.TeahouseSkyClock.lampSlot
    readonly property color surface: Colours.palette.m3surface
    readonly property color accent: Colours.palette.m3primary
    readonly property color stockSurface: Colours.current.m3surface
    readonly property color badgeInk: Colours.tPalette.m3onSurfaceVariant
    readonly property bool dark: !Colours.light
    onWeatherSunriseChanged: publishWeather()
    onWeatherSunsetChanged: publishWeather()
    function publishWeather() {
        Weather.cc = {sunrise: weatherSunrise, sunset: weatherSunset, weatherCode: 3};
        Solar.TeahouseSkyClock.observedAt = Solar.TeahouseSkyClock.now.getTime();
    }
    Component.onCompleted: Solar.TeahouseSkyClock.ticker.stop()
    function at(iso) { Solar.TeahouseSkyClock.now = new Date(iso); }
    function preview(slot) { return Solar.TeahouseSkyClock.ipc.preview(slot); }
    function nativePreview(on) {
        if (on) Colours.load('{"mode":"light","colours":{"surface":"ffffee"}}', true);
        Colours.showPreview = on;
    }
    Room.DesktopTeahouse { anchors.fill: parent; attachedScreen: "Artist 24 Pro" }
}
''', encoding='utf-8')
    app = QGuiApplication([])
    view = QQuickView()
    view.engine().addImportPath(str(imports))
    view.setSource(QUrl.fromLocalFile(str(fixture_file)))
    root = view.rootObject()
    assert root is not None, [error.toString() for error in view.errors()]
    view.show()

    def until(condition):
        deadline = time.monotonic() + 7
        while not condition() and time.monotonic() < deadline:
            app.processEvents()
            time.sleep(.01)
        assert condition(), 'Qt binding/asset did not settle'

    def dispatch(method, *args):
        return getattr(root, method)(*args)

    until(lambda: any('TeahouseLightCycle' in o.metaObject().className() for o in root.findChildren(type(root))))
    room = next(o for o in root.findChildren(type(root)) if 'TeahouseLightCycle' in o.metaObject().className())
    root.setProperty('location', '43.65,-79.38')
    root.setProperty('schemeText', json.dumps({'name': 'manual', 'flavour': 'fixture', 'mode': 'light',
                                               'colours': {'surface': 'eedddd'}}))
    until(lambda: root.property('stockSurface').name() == '#eedddd')
    for n, when, surface, accent in (
        (3, '2026-06-29T04:00:00Z', '#121a29', '#b6ccff'), (0, '2026-06-29T09:38:00Z', '#1e1728', '#d7bcff'),
        (1, '2026-06-29T16:00:00Z', '#131c16', '#97cdb5'), (2, '2026-06-30T01:00:00Z', '#251813', '#ffb787'),
    ):
        dispatch('at', when)
        until(lambda: root.property('lightSlot') == n and room.property('current') == n)
        assert root.property('lampSlot') == n and room.property('requested') == n and room.property('ready')
        assert (root.property('surface').name(), root.property('accent').name()) == (surface, accent)
        assert root.property('dark') and root.property('stockSurface').name() == '#eedddd'
        print(f'PASS Qt {qVersion()}: phase {n}, {surface}/{accent}, actual room plate accepted')
    assert dispatch('preview', 0) == 'ok'
    until(lambda: root.property('lightSlot') == 0 and root.property('surface').name() == '#1e1728')
    dispatch('nativePreview', True)
    until(lambda: root.property('surface').name() == '#ffffee' and not root.property('dark'))
    dispatch('nativePreview', False)
    until(lambda: root.property('surface').name() == '#1e1728')
    assert dispatch('preview', -1) == 'ok'
    until(lambda: root.property('lightSlot') == 2)
    root.setProperty('location', 'invalid')
    until(lambda: root.property('lampSlot') == -1)
    dispatch('at', '2026-06-29T12:00:00')
    until(lambda: root.property('lightSlot') == 1 and root.property('surface').name() == '#131c16')
    root.setProperty('weatherSunrise', '2026-06-29T12:06')
    root.setProperty('weatherSunset', '2026-06-29T21:00')
    until(lambda: root.property('lightSlot') == 0 and root.property('surface').name() == '#1e1728')
    assert root.property('stockSurface').name() == '#eedddd'
    view.close()
    print('PASS Qt: shared preview, independent native preview/manual palette, legacy weather and local-hours fallbacks')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('colours', type=Path)
    parser.add_argument('background', type=Path)
    parser.add_argument('--qt', action='store_true')
    args = parser.parse_args()
    # The installer refuses linked destination ancestors. On macOS, TMPDIR
    # commonly runs through /var, so resolve the test root before creating it.
    with tempfile.TemporaryDirectory(prefix='windots-solar-fixture-', dir=Path(tempfile.gettempdir()).resolve()) as tmp:
        root = Path(tmp)
        install_fixture(root / 'shell', args.colours, args.background)
        if args.qt:
            os.environ.setdefault('QT_QPA_PLATFORM', 'offscreen')
            os.environ.setdefault('QT_QUICK_BACKEND', 'software')
            qt_fixture(root / 'shell', root / 'imports')


if __name__ == '__main__':
    main()
