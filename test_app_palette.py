"""Check native app preset roles against Aether, including positional ANSI slots."""
import json
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent


def read(path):
    return json.loads((ROOT / path).read_text(encoding='utf-8'))


class PaletteTests(unittest.TestCase):
    def check_roles(self, data, roles):
        palette = read('aether/themes/forest-mist-dark.json')['colours']
        for key, role in roles.items():
            with self.subTest(key=key):
                self.assertEqual(data[key], '#' + palette[role].upper())

    def test_terminal(self):
        terminal = read('terminal/Forest-Mist.json')
        scheme, = terminal['schemes']
        theme, = terminal['themes']
        self.assertEqual(scheme['name'], theme['name'])
        names = 'black red green yellow blue purple cyan white'.split()
        slots = names + ['bright' + name.capitalize() for name in names]
        self.check_roles(scheme, dict(background='background', foreground='onBackground',
                                     cursorColor='primary', selectionBackground='primaryContainer',
                                     **{name: f'term{i}' for i, name in enumerate(slots)}))
        self.check_roles(theme['tab'], dict(background='surfaceContainerHigh', unfocusedBackground='surfaceContainerLow'))
        self.check_roles(theme['tabRow'], dict(background='surfaceContainerLowest', unfocusedBackground='background'))

    def test_files(self):
        self.check_roles(read('files/caelestia-style.json'), dict(accent='primary', onAccent='onPrimary',
                         selected='primaryContainer', hover='surfaceContainerHigh', pressed='surfaceVariant',
                         panel='surfaceContainer', outline='outlineVariant'))
        areas = {'': 'background', 'FileArea': 'surface', 'Sidebar': 'surfaceContainerLow',
                 'InfoPane': 'surfaceContainerLow', 'AddressBar': 'surfaceContainer', 'Toolbar': 'surfaceContainer'}
        self.check_roles(read('files/appearance.json'), {f'AppTheme{k}BackgroundColor': v for k, v in areas.items()})


if __name__ == '__main__':
    unittest.main()
