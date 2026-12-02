"""Exercise restore against disposable stock, Bamboo and WorkspaceAppearance roots."""
import hashlib
import json
from pathlib import Path
from shutil import copytree
import subprocess
import sys
from tempfile import TemporaryDirectory

package = Path(__file__).resolve().parents[1]
manifest = json.loads((package / 'manifest.json').read_text(encoding='utf-8'))
sha = lambda data: hashlib.sha256(data).hexdigest()


def check(stock, expected_mount, bamboo_patch=None, keep_stock=None):
    with TemporaryDirectory(prefix='windots-restore-') as tmp:
        shell = Path(tmp).resolve()
        background = shell / 'modules/background'
        background.mkdir(parents=True)
        entry = background / 'Background.qml'
        backup = background / 'Background.before-teahouse-v3.qml.backup'
        unrelated = background / 'Unrelated.qml'
        unrelated.write_bytes(b'untouched')
        entry.write_bytes(stock)
        if bamboo_patch:
            subprocess.run(['git', '-c', 'core.autocrlf=false', 'apply', '--whitespace=nowarn',
                            str(bamboo_patch)], cwd=background, check=True)
            assert sha(entry.read_bytes()) == manifest['bamboo_background']
            entry.write_bytes(entry.read_bytes().replace(b'\n', b'\r\n'))
        before = entry.read_bytes()
        base_set = set(background.iterdir())

        def run(*args, fail=None):
            p = subprocess.run([sys.executable, str(package / 'restore.py'), '--shell', str(shell), *args],
                               capture_output=True, text=True)
            if fail:
                assert p.returncode == 1 and fail in p.stderr, p.stderr
            else:
                assert p.returncode == 0, p.stderr
                print(p.stdout.strip())
            return p.stdout

        assert len(manifest['assets']) == 52
        assert '52 missing assets' in run()
        assert set(background.iterdir()) == base_set and entry.read_bytes() == before
        entry.write_bytes(before + b'// local edit\n')
        run('--apply', fail='does not match')
        assert set(background.iterdir()) == base_set
        entry.write_bytes(before)
        collision = background / 'samsung_spiral_stair/ReadingRoom.qml'
        collision.parent.mkdir()
        collision.write_bytes(b'locally modified')
        run('--apply', fail='Local asset differs')
        assert set(background.iterdir()) == base_set | {collision.parent}
        assert collision.read_bytes() == b'locally modified' and not backup.exists()
        collision.unlink()
        if sys.platform != 'win32':
            collision.parent.rmdir()
            collision.parent.symlink_to(shell, target_is_directory=True)
            run('--apply', fail='Refusing to follow link')
            assert not (shell / 'ReadingRoom.qml').exists() and not backup.exists()
            collision.parent.unlink()
        run('--apply')
        assert backup.read_bytes() == before and unrelated.read_bytes() == b'untouched'
        after = entry.read_bytes()
        assert sha(after.replace(b'\r\n', b'\n')) == expected_mount
        if bamboo_patch:
            assert after.count(b'\r\n') == after.count(b'\n')
        actual = {f.relative_to(background).as_posix(): sha(f.read_bytes())
                  for slot in {n.split('/')[0] for n in manifest['assets']}
                  for f in (background / slot).rglob('*') if f.is_file()}
        assert actual == manifest['assets']
        assert not (background / 'lg_forest_fog_3').exists()
        assert b'lg_forest_fog_3' not in after and b'LG ULTRAGEAR+' not in after
        assert '0 missing assets' in run()
        run('--apply')
        assert entry.read_bytes() == after and backup.read_bytes() == before
        if keep_stock:
            copytree(background, keep_stock.resolve())
        # Rehearse the documented undo on this disposable target: exact prior
        # routing bytes, untouched unrelated file, retained inert payload.
        backup.replace(entry)
        assert entry.read_bytes() == before and not backup.exists()
        assert unrelated.read_bytes() == b'untouched'
        assert '0 missing assets' in run()
        run('--apply')
        assert entry.read_bytes() == after and backup.read_bytes() == before


if __name__ == '__main__':
    args = sys.argv[1:]
    if len(args) not in (3, 4):
        raise SystemExit('Usage: verify-restore.py STOCK_QML PUBLISHED_BAMBOO_PATCH PR12_STOCK_QML [RETAIN_DIR]')
    stock = Path(args[0]).read_bytes()
    pr12 = Path(args[2]).read_bytes()
    assert sha(stock) == manifest['stock_background']
    assert sha(pr12) == manifest['workspace_appearance_stock_background']
    keep = Path(args[3]) if len(args) == 4 else None
    check(pr12, manifest['workspace_appearance_mounted_background'],
          keep_stock=keep / 'workspace-appearance' if keep else None)
    check(stock, manifest['mounted_background'], keep_stock=keep / 'legacy' if keep else None)
    check(stock, manifest['mounted_background'], bamboo_patch=Path(args[1]).resolve())
    print('PASS: all three restores, no-op repeats, refusal controls, exact undo and reapply')
