"""Native Qt smoke test of an already-restored modules/background tree.
Run with PySide6 6.10+; Aether's services are inert local fixtures.
"""
from pathlib import Path
import re
import sys
import tempfile
import time

from PySide6.QtCore import QUrl
from PySide6.QtGui import QGuiApplication, QImage
from PySide6.QtQml import QQmlComponent, QJSEngine
from PySide6.QtQuick import QQuickView

background = Path(sys.argv[1]).resolve()
app = QGuiApplication([])
script = QJSEngine()
route = (background / 'Background.qml').read_text(encoding='utf-8')
roles = (
    ('Artist 24 Pro', 'teahouse_solar_room_3/DesktopTeahouse.qml', [2560, 1440]),
    ('LC34G55T', 'samsung_spiral_stair/ReadingRoom.qml', [1440, 3440]),
)

# Evaluate the exact restored binding expressions with synthetic display models.
for model, _, (width, height) in roles:
    match = re.search(r'active: (win\.modelData\.model === "' + re.escape(model) + r'"[^\n]*\n(?:\s+&&[^\n]*\n)*)', route)
    assert match, model
    binding = match[1]
    js = script.evaluate('(' + 'function(model, count, width, height, wallpaper) {'
                         'const win = {modelData:{model}, contentItem:{Config:{background:{wallpaperEnabled:wallpaper}}}}; '
                         'const Screens = {screens:Array.from({length:count},()=>({model}))}; '
                         'return ' + binding.strip() + '; })')
    assert js.isCallable(), js.toString()
    def probe(m, count, w, h, enabled=True):
        return js.call([script.toScriptValue(x) for x in (m, count, w, h, enabled)]).toBool()
    assert probe(model, 1, width, height)
    assert not probe(model, 2, width, height)
    assert not probe('Unrelated display', 1, width, height)
    assert not probe('LG ULTRAGEAR+', 1, 5120, 2160)
    if model == 'Artist 24 Pro':
        assert not probe(model, 1, width, height, False)
    else:
        assert not probe(model, 1, height, width)
        assert not probe(model, 1, 0, 0)
assert 'active: Config.background.wallpaperEnabled' in route
assert 'Config.background.desktopClock.enabled && !teahouse.item?.ready' in route
assert 'lg_forest_fog_3' not in route and 'LG ULTRAGEAR+' not in route
print('PASS: restored role bindings, duplicate/unrelated/wrong-orientation rejection, clock gating, and LG stock fallback')

if '--workspace-appearance' in sys.argv[2:]:
    assert re.search(r'sourceComponent: Wallpaper \{\s+screen: win\.modelData\b', route)
    # Samsung stays in the stock host, above its base (z=1) and incoming (z=2) art.
    mount = route.split('sourceComponent: Wallpaper {', 1)[1].split('Visualiser {', 1)[0]
    loaders = mount.split('Loader {')[1:]
    assert len(loaders) == 1 and 'win.modelData.model === "LC34G55T"' in loaders[0]
    depth = re.search(r'(?m)^\s*z: (\d+)\s*$', loaders[0])
    assert depth and int(depth[1]) > 2
    print('PASS: stock Wallpaper screen binding and Samsung overlay depth')

# Decode every raster using the same image stack as Qt Quick.
for model, _, size in roles:
    slot = next(path.split('/')[0] for name, path, _ in roles if name == model)
    paths = sorted((background / slot).rglob('*.png'))
    assert len(paths) == {'Artist 24 Pro': 7, 'LC34G55T': 1}[model]
    for p in paths:
        image = QImage(str(p))
        expected = [1600, 900] if model == 'Artist 24 Pro' else size
        if p.name in {'ShaftKeys.png', 'SunsetAir.png'}:
            expected = [800, 450]
        assert [image.width(), image.height()] == expected, p
print('PASS: 8 runtime PNGs decoded at expected sizes')

with tempfile.TemporaryDirectory(prefix='teahouse-qt-') as tmp:
    imports = Path(tmp)
    services = imports / 'qs/services'
    ipc = imports / 'Quickshell/Io'
    services.mkdir(parents=True)
    ipc.mkdir(parents=True)
    service_fields = {'Weather': 'property var cc: null', 'Time': 'property date date: new Date()',
                      'Players': 'property var active: null', 'Audio': 'property var sink: null; property real volume: 0.5'}
    (services / 'qmldir').write_text('module qs.services\n' + ''.join(f'singleton {name} 1.0 {name}.qml\n' for name in service_fields))
    for name, text in service_fields.items():
        (services / f'{name}.qml').write_text('pragma Singleton\nimport QtQuick\nQtObject { ' + text + ' }\n')
    (ipc / 'qmldir').write_text('module Quickshell.Io\nIpcHandler 1.0 IpcHandler.qml\n')
    (ipc / 'IpcHandler.qml').write_text('import QtQuick\nQtObject { property string target }\n')
    view = QQuickView()
    view.engine().addImportPath(str(imports))
    for model, rel, size in roles:
        component = QQmlComponent(view.engine(), QUrl.fromLocalFile(str(background / rel)))
        props: dict[str, int | str] = {'width': size[0], 'height': size[1]}
        if model != 'LC34G55T':
            props['attachedScreen'] = model
        obj = component.createWithInitialProperties(props)
        assert obj is not None, [error.toString() for error in component.errors()]
        view.resize(*size)
        obj.setParentItem(view.contentItem())
        view.show()
        ready = 'ready' if model != 'LC34G55T' else 'visible'
        deadline = time.monotonic() + 12
        while not obj.property(ready) and time.monotonic() < deadline:
            app.processEvents()
            time.sleep(.015)
        assert obj.property(ready), (model, [child.property('ready') for child in obj.children()])
        print('READY:', model)
        obj.setParentItem(None)
        obj.deleteLater()
        app.processEvents()
    view.close()
print('PASS: both restored QML components ready in Qt with inert service fixtures')
