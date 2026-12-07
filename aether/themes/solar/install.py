"""Check, install or remove the opt-in Aether solar palette overlay while Aether is closed."""

import argparse
import hashlib
import json
import os
from pathlib import Path
import re
from tempfile import NamedTemporaryFile

HERE = Path(__file__).resolve().parent
ART = HERE.parents[1] / 'teahouse-desktop'
BACKGROUND = Path('modules/background')
CLOCK = BACKGROUND / 'teahouse_solar_clock_3'
COLOURS = Path('services/Colours.qml')
# Aether c646788: shell/services/Colours.qml (same bytes at the WorkspaceAppearance merge).
STOCK_COLOURS = 'c984e0afa48ec02212f17e0c2b2971fefb335b8904a708e7ad0dfea18408f79d'

COLOUR_EDITS = (
    ('import qs.utils\n', '''import qs.utils
import "../modules/background/teahouse_solar_clock_3" as SolarClock
import "WindotsSolarPalettes.js" as SolarPresets
'''),
    ('    readonly property bool light: showPreview ? previewLight : currentLight\n',
     '    readonly property bool light: showPreview ? previewLight : (solarPalette ? false : currentLight)\n'),
    ('    readonly property M3Palette palette: showPreview ? preview : current\n', '''    // Keep manual scheme.json and the native wallpaper preview independent of this overlay.
    readonly property M3Palette palette: showPreview ? preview : (solarPalette ?? current)
    readonly property M3Palette solarPalette: solarReady ? solarPalettes[SolarClock.TeahouseSkyClock.slot] : null
    readonly property var solarPalettes: [solarDawn, solarDay, solarDusk, solarNight]
    property bool solarReady: false
    M3Palette { id: solarDawn }
    M3Palette { id: solarDay }
    M3Palette { id: solarDusk }
    M3Palette { id: solarNight }
    IpcHandler {
        target: "windotsSolarTheme"
        function status(): string {
            return JSON.stringify({slot: SolarClock.TeahouseSkyClock.slot,
                solar: root.solarReady && !root.showPreview,
                surface: root.palette.m3surface.toString(), primary: root.palette.m3primary.toString()});
        }
    }
    Component.onCompleted: {
        root.requestReloadHyprRules();
        for (let i = 0; i < solarPalettes.length; ++i)
            fillPalette(solarPalettes[i], SolarPresets.presets[i]);
        solarReady = true;
    }
'''),
    ('        for (const [name, colour] of Object.entries(scheme.colours)) {',
     '''        fillPalette(colours, scheme.colours);
    }

    function fillPalette(colours: M3Palette, entries: var): void {
        for (const [name, colour] of Object.entries(entries)) {'''),
    ('    Component.onCompleted: root.requestReloadHyprRules()\n\n    Connections {\n        function onConfigReloaded(): void {',
     '    Connections {\n        function onConfigReloaded(): void {'),
)

CLOCK_EDITS = (
    ('import QtQuick\n', 'import QtQuick\nimport Quickshell\n'),
    ('import qs.services as Services\n', 'import qs.services as Services\nimport "WindotsSolarSchedule.js" as Lamp\n'),
    ('    readonly property int slot: overrideSlot >= 0 ? overrideSlot : !solarValid\n', '''    property var lampSite: null
    readonly property string localData: (Quickshell.env("LOCALAPPDATA") || "").replace(/\\\\/g, "/")
    readonly property int lampSlot: Lamp.slot(now.getTime() / 1000, lampSite)
    readonly property int slot: overrideSlot >= 0 ? overrideSlot : lampSlot >= 0 ? lampSlot : legacySlot
    readonly property int legacySlot: !solarValid
'''),
    ('    readonly property Timer ticker: Timer {', '''    readonly property FileView lampLocation: FileView {
        path: clock.localData ? clock.localData + "/Corner Lamp/solar-location.txt" : ""
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: clock.lampSite = Lamp.location(text())
        onLoadFailed: clock.lampSite = null
    }
    readonly property Timer ticker: Timer {'''),
    ('JSON.stringify({slot:clock.slot, preview:clock.overrideSlot>=0, solar:clock.solarValid})',
     '''JSON.stringify({slot:clock.slot, preview:clock.overrideSlot>=0, solar:clock.lampSlot>=0 || clock.solarValid,
            source:clock.lampSlot>=0 ? "corner-lamp-location" : clock.solarValid ? "weather" : "local-hours"})'''),
)


def digest(data):
    return hashlib.sha256(data).hexdigest()


def safe_path(path):
    for part in (*reversed(path.parents), path):
        if part.is_symlink() or part.is_junction():
            raise ValueError(f'Refusing linked path: {part}')
    if path.exists() and not path.is_file():
        raise ValueError(f'Expected a regular file: {path}')
    return path


def normalized(data):
    lf = data.replace(b'\r\n', b'\n')
    if b'\r' in lf or (b'\r\n' in data and data.count(b'\n') != data.count(b'\r\n')):
        raise ValueError('Cannot preserve mixed line endings.')
    return lf


def transition(data, stock_hash, edits, undo):
    lf = normalized(data)
    installed = digest(lf) != stock_hash
    if installed:
        # Undo in reverse order; exact stock fingerprint also detects any local edit.
        stock = lf
        for before, after in reversed(edits):
            if stock.count(after.encode()) != 1:
                raise ValueError('Unknown or locally edited QML.')
            stock = stock.replace(after.encode(), before.encode(), 1)
        if digest(stock) != stock_hash:
            raise ValueError('Unknown or locally edited QML.')
    else:
        stock = lf
    if installed != undo:
        return data, installed
    if not undo:
        for before, after in edits:
            if stock.count(before.encode()) != 1:
                raise ValueError('Pinned QML no longer has its expected edit anchor.')
            stock = stock.replace(before.encode(), after.encode(), 1)
    return (stock.replace(b'\n', b'\r\n') if b'\r\n' in data else stock), installed


def palette_payload():
    day = json.loads((HERE.parent / 'forest-mist-dark.json').read_text(encoding='utf-8'))
    looks = [json.loads((HERE / f'{name}.json').read_text(encoding='utf-8'))
             for name in ('lilac-sunrise', 'ember-sunset', 'ink-night')]
    ordered = (looks[0], day, looks[1], looks[2])
    keys = day['colours'].keys()
    for look in ordered:
        if (look['mode'] != 'dark' or look['colours'].keys() != keys
                or not all(re.fullmatch('[0-9a-fA-F]{6}', value) for value in look['colours'].values())):
            raise ValueError(f'Invalid dark palette roles: {look["name"]}')
    return ('.pragma library\nconst presets = ' + json.dumps([look['colours'] for look in ordered], indent=2) + ';\n').encode()


def replace(path, old, new):
    if path.read_bytes() != old:
        raise ValueError(f'File changed after preflight: {path}')
    staged = None
    try:
        with NamedTemporaryFile(dir=path.parent, prefix='.windots-solar-', delete=False) as tmp:
            staged = Path(tmp.name)
            tmp.write(new)
        staged.chmod(path.stat().st_mode & 0o777)
        os.replace(staged, path)
    finally:
        if staged is not None:
            staged.unlink(missing_ok=True)


def run(shell, mode, reviewed_background=None):
    undo = mode == 'undo'
    art = json.loads((ART / 'manifest.json').read_text(encoding='utf-8'))
    if not undo:
        mount = safe_path(shell / BACKGROUND / 'Background.qml').read_bytes()
        if (digest(normalized(mount)) != art['workspace_appearance_mounted_background']
                and (reviewed_background != digest(mount)
                     or normalized(mount).count(b'setSource("teahouse_solar_room_3/DesktopTeahouse.qml", {') != 1)):
            raise ValueError('Restore the pinned WorkspaceAppearance Teahouse mount first; local routing was not changed.')
        for name in ('teahouse_solar_clock_3/qmldir', 'teahouse_solar_room_3/DesktopTeahouse.qml'):
            if digest(safe_path(shell / BACKGROUND / name).read_bytes()) != art['assets'][name]:
                raise ValueError(f'Teahouse consumer does not match the pinned restore: {name}')

    changes = []
    for relative, stock_hash, edits in (
        (CLOCK / 'TeahouseSkyClock.qml', art['assets']['teahouse_solar_clock_3/TeahouseSkyClock.qml'], CLOCK_EDITS),
        (COLOURS, STOCK_COLOURS, COLOUR_EDITS),
    ):
        path = safe_path(shell / relative)
        before = path.read_bytes()
        try:
            after, installed = transition(before, stock_hash, edits, undo)
        except ValueError as exc:
            raise ValueError(f'{relative}: {exc} Leave local edits in place.') from exc
        changes.append((path, before, after, installed))

    assets = []
    for relative, data in (
        (CLOCK / 'WindotsSolarSchedule.js', (HERE / 'SolarSchedule.js').read_bytes()),
        (COLOURS.parent / 'WindotsSolarPalettes.js', palette_payload()),
    ):
        path = safe_path(shell / relative)
        present = path.exists()
        if present and path.read_bytes() != data:
            raise ValueError(f'Keeping different local asset: {relative}')
        assets.append((path, data, present))

    if mode == 'check':
        if all(installed for _, _, _, installed in changes) and all(present for _, _, present in assets):
            return 'Check OK: solar overlay is installed.'
        return 'Check OK: compatible with the solar overlay; Apply will install or complete it.'
    if not undo:
        for path, data, present in assets:
            if not present:
                with path.open('xb') as out:
                    out.write(data)
            if path.read_bytes() != data:
                raise ValueError(f'Asset readback failed: {path}')
    for path, before, after, _ in (reversed(changes) if undo else changes):
        if before != after:
            replace(path, before, after)
        if path.read_bytes() != after:
            raise ValueError(f'QML readback failed: {path}')
    if undo:
        for path, data, present in assets:
            if present:
                if path.read_bytes() != data:
                    raise ValueError(f'Keeping newer local asset: {path}')
                path.unlink()
            if path.exists():
                raise ValueError(f'Asset removal readback failed: {path}')
    return 'Undo OK: stock QML restored.' if undo else 'Apply OK: solar overlay and four palettes verified.'


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--shell', type=Path, required=True, help='effective Aether shell root containing services and modules')
    parser.add_argument('--mode', choices=('check', 'apply', 'undo'), default='check')
    parser.add_argument('--reviewed-background', help='exact raw SHA-256 of a reviewed Teahouse host with local routing')
    args = parser.parse_args()
    try:
        print(run(args.shell.absolute(), args.mode, args.reviewed_background))
    except (OSError, ValueError) as exc:
        parser.exit(1, f'{exc}\n')


if __name__ == '__main__':
    main()
