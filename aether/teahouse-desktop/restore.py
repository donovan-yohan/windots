"""Check or restore the Artist and Samsung art into an Aether shell tree."""

import argparse
import hashlib
import json
import os
from pathlib import Path, PurePosixPath
import subprocess
from tempfile import TemporaryDirectory, NamedTemporaryFile


PACKAGE = Path(__file__).resolve().parent
SLOTS = {'samsung_spiral_stair',
         'teahouse_solar_clock_3', 'teahouse_solar_room_3'}


def digest(data):
    return hashlib.sha256(data).hexdigest()


def reject_link(path):
    is_junction = getattr(path, 'is_junction', lambda: False)
    if path.is_symlink() or is_junction():
        raise ValueError(f'Refusing to follow link: {path}')


def restore(shell, apply):
    manifest = json.loads((PACKAGE / 'manifest.json').read_text(encoding='utf-8'))
    background = shell / 'modules' / 'background'
    entry = background / 'Background.qml'
    backup = background / 'Background.before-teahouse-v3.qml.backup'
    for path in reversed((entry, *entry.parents)):
        reject_link(path)
    reject_link(backup)
    if not entry.is_file():
        raise ValueError('A regular Background.qml is required.')
    before = entry.read_bytes()
    canonical = before.replace(b'\r\n', b'\n')
    current = digest(canonical)
    legacy = manifest['mounted_background']
    appearance = manifest['workspace_appearance_mounted_background']
    routes = {
        manifest['stock_background']: ('legacy stock', 'background.patch', legacy),
        manifest['bamboo_background']: ('Bamboo', 'background-from-bamboo.patch', legacy),
        legacy: ('legacy v3 already mounted', None, legacy),
        manifest['workspace_appearance_stock_background']:
            ('WorkspaceAppearance stock', 'background-from-workspace-appearance.patch', appearance),
        appearance: ('WorkspaceAppearance v3 already mounted', None, appearance),
    }
    if current not in routes:
        raise ValueError('Background.qml does not match pinned stock, Bamboo, or a known v3 route. '
                         'Keep local edits; review the routing patch manually.')
    role, patch, mounted = routes[current]
    if patch and backup.exists():
        raise ValueError('A previous routing backup exists; reconcile it before restoring.')

    # The manifest lists only runtime files, not captures, profiles, or settings.
    writes = []
    for name, expected in manifest['assets'].items():
        relative = PurePosixPath(name)
        if (len(relative.parts) < 2 or relative.parts[0] not in SLOTS
                or relative.as_posix() != name
                or any(part in {'.', '..'} or ':' in part or '\\' in part for part in relative.parts)):
            raise ValueError(f'Unexpected asset path: {name}')
        source = PACKAGE / 'modules' / 'background' / relative
        if digest(source.read_bytes()) != expected:
            raise ValueError(f'Archived asset digest mismatch: {name}')
        dest = background / relative
        for depth in range(1, len(relative.parts) + 1):
            path = background.joinpath(*relative.parts[:depth])
            reject_link(path)
            if path != dest and path.exists() and not path.is_dir():
                raise ValueError(f'Local asset parent is not a directory: {name}')
        if dest.exists():
            if not dest.is_file() or digest(dest.read_bytes()) != expected:
                raise ValueError(f'Local asset differs: {name}')
        else:
            writes.append((source, dest, expected))

    with TemporaryDirectory(prefix='teahouse-') as tmp:
        shadow = Path(tmp) / entry.name
        shadow.write_bytes(canonical)
        if patch:
            subprocess.run(['git', '-c', 'core.autocrlf=false', '-c', 'core.eol=lf', 'apply',
                            '--whitespace=nowarn', str(PACKAGE / patch)],
                           cwd=tmp, check=True)
        after = shadow.read_bytes()
    if digest(after) != mounted:
        raise ValueError('Patch did not reconstruct the verified mount.')
    if not apply:
        return f'Check OK: {len(writes)} missing assets; routing {role}.'
    for source, dest, expected in writes:
        data = source.read_bytes()
        if digest(data) != expected:
            raise ValueError(f'Archived asset changed during restore: {source.name}')
        dest.parent.mkdir(parents=True, exist_ok=True)
        with dest.open('xb') as output:
            output.write(data)
    for name, expected in manifest['assets'].items():
        if digest((background / name).read_bytes()) != expected:
            raise ValueError(f'Asset readback failed: {name}')
    if patch:
        if entry.read_bytes() != before:
            raise ValueError('Routing changed during restore; assets copied, routing untouched.')
        if b'\r\n' in before and b'\n' not in before.replace(b'\r\n', b''):
            after = after.replace(b'\n', b'\r\n')
        with backup.open('xb') as output:
            output.write(before)
        replacement = None
        try:
            with NamedTemporaryFile(dir=background, prefix='Background.teahouse.', delete=False) as output:
                replacement = Path(output.name)
                output.write(after)
            os.replace(replacement, entry)
        finally:
            if replacement is not None:
                replacement.unlink(missing_ok=True)
    if digest(entry.read_bytes().replace(b'\r\n', b'\n')) != mounted:
        raise ValueError('Routing readback failed.')
    return f'Restore OK: verified routing and {len(manifest["assets"])} runtime files.'


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--shell', type=Path, required=True, help='Aether root containing modules/background')
    parser.add_argument('--apply', action='store_true', help='write assets and patch routing; otherwise read only')
    args = parser.parse_args()
    try:
        print(restore(args.shell.absolute(), args.apply))
    except (OSError, ValueError, subprocess.CalledProcessError) as exc:
        parser.exit(1, f'{exc}\n')


if __name__ == '__main__':
    main()
