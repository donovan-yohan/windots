"""Check or restore the two-display Teahouse overlay into an Aether shell tree."""

import argparse
import hashlib
import json
import os
from pathlib import Path
import subprocess
from tempfile import TemporaryDirectory


PACKAGE = Path(__file__).resolve().parent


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
    backup = background / 'Background.before-teahouse.qml.backup'
    for path in (shell, shell / 'modules', background, entry, backup):
        reject_link(path)
    before = entry.read_bytes()
    current = digest(before)
    stock = current == manifest['stock_background']
    if not stock and current != manifest['mounted_background']:
        raise ValueError('Background.qml is neither the pinned stock file nor the mounted snapshot.')
    if stock and backup.exists():
        raise ValueError('A previous routing backup exists; reconcile it before restoring.')

    # The manifest lists only runtime files, not captures, profiles, or settings.
    slots = {'samsung_spiral_stair', 'teahouse_bamboo_readout'}
    writes = []
    for name, expected in manifest['assets'].items():
        relative = Path(name)
        if relative.is_absolute() or relative.parts[0] not in slots or '..' in relative.parts:
            raise ValueError(f'Unexpected asset path: {name}')
        source = PACKAGE / 'modules' / 'background' / relative
        data = source.read_bytes()
        if digest(data) != expected:
            raise ValueError(f'Archived asset digest mismatch: {name}')
        dest = background / relative
        for path in (dest, *dest.parents):
            if path == background:
                break
            reject_link(path)
        if dest.exists():
            if digest(dest.read_bytes()) != expected:
                raise ValueError(f'Local asset differs: {name}')
        else:
            writes.append((dest, data))

    with TemporaryDirectory(prefix='teahouse-') as tmp:
        shadow = Path(tmp) / entry.name
        shadow.write_bytes(before)
        if stock:
            subprocess.run(['git', '-c', 'core.autocrlf=false', '-c', 'core.eol=lf', 'apply',
                            '--whitespace=nowarn', str(PACKAGE / 'background.patch')],
                           cwd=tmp, check=True)
        after = shadow.read_bytes()
    if digest(after) != manifest['mounted_background']:
        raise ValueError('Patch did not reconstruct the verified mount.')
    if not apply:
        return f'Check OK: {len(writes)} missing assets; routing {"stock" if stock else "already mounted"}.'
    for dest, data in writes:
        dest.parent.mkdir(parents=True, exist_ok=True)
        with dest.open('xb') as output:
            output.write(data)
    if stock:
        if entry.read_bytes() != before:
            raise ValueError('Routing changed during restore; assets copied, routing untouched.')
        with backup.open('xb') as output:
            output.write(before)
        replacement = background / 'Background.teahouse.installing'
        with replacement.open('xb') as output:
            output.write(after)
        os.replace(replacement, entry)
    if digest(entry.read_bytes()) != manifest['mounted_background']:
        raise ValueError('Routing readback failed.')
    for name, expected in manifest['assets'].items():
        if digest((background / name).read_bytes()) != expected:
            raise ValueError(f'Asset readback failed: {name}')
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
