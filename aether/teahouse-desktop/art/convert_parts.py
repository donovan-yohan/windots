"""Import each authored OBJ in an isolated Balsam process and keep only its mesh."""
import argparse
from concurrent.futures import ThreadPoolExecutor
import json
from pathlib import Path
import re
import shutil
import subprocess
import tempfile


def main():
    args = argparse.ArgumentParser()
    args.add_argument('output', type=Path)
    args = args.parse_args()
    output = args.output.resolve()
    runtime = output / 'runtime'
    destination = runtime / 'meshes'
    destination.mkdir(parents=True, exist_ok=True)
    manifest = json.loads((runtime / 'Scene.js').read_text().split('const data = ', 1)[1])
    names = sorted(row['name'] for rows in manifest['meshes'].values() for row in rows)

    def convert(name):
        with tempfile.TemporaryDirectory(dir=output, prefix='balsam-') as directory:
            subprocess.run(['pyside6-balsam', '-o', directory, str(output / 'obj' / f'{name}.obj')],
                           check=True, capture_output=True, text=True)
            root = Path(directory)
            generated, = root.glob('*.qml')
            qml = generated.read_text()
            assert f'objectName: "{name}"' in qml, generated
            path, = re.findall(r'source: "(meshes/[^"\n]+\.mesh)"', qml)
            assert (root / path).stat().st_size > 100, path
            shutil.copyfile(root / path, destination / f'{name}_mesh.mesh')

    with ThreadPoolExecutor(max_workers=4) as pool:
        list(pool.map(convert, names))
    assert {p.name for p in destination.glob('*.mesh')} == {f'{n}_mesh.mesh' for n in names}
    print('QT_MESHES_OK', len(names), sum(row['triangles'] for rows in manifest['meshes'].values() for row in rows))


if __name__ == '__main__':
    main()
