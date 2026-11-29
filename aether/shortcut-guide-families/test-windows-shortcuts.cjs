'use strict';

const assert = require('node:assert/strict');
const { readFileSync } = require('node:fs');
const { join } = require('node:path');
const test = require('node:test');
const { rows } = require('./WindowsShortcuts.js');

const ids = (items) => items.map((row) => row.id);

test('only the exact chords claimed by shell or WM are hidden, across aliases', () => {
    const occupied = [
        'Super+H', 'Windows key+E', 'mEtA + w', 'ALT+TAB', 'Shift+Control+Escape',
        'Control+Windows+ArrowLeft', 'Win+Shift+s', 'Ctrl+Alt+Space', 'Alt+Print Screen',
    ];
    const all = ids(rows([], {}));
    const claimed = [
        'windows:voice-dictation', 'windows:file-explorer', 'windows:widgets',
        'windows:switch-windows', 'windows:task-manager', 'windows:desktop-left',
        'windows:region-screenshot', 'windows:window-screenshot',
    ];
    for (const id of claimed) assert.ok(all.includes(id), `positive control: ${id}`);
    assert.deepEqual(ids(rows(occupied, {})), all.filter((id) => !claimed.includes(id)));
    assert.ok(ids(rows(occupied, {})).includes('windows:window-menu'));
});

test('a claimed alternate leaves an unclaimed alternate; all claimed removes the action', () => {
    assert.deepEqual(rows(['Win+Period']).find((row) => row.id === 'windows:emoji').keys, ['Super+;']);
    assert.ok(!ids(rows(['Win+Period', 'Super+Semicolon'])).includes('windows:emoji'));
    const all = rows();
    assert.deepEqual(rows(all.flatMap((row) => row.keys)), []);
});

test('custom tags are additive, trusted, and isolated to the exact row ID', () => {
    const occupied = Object.freeze(['Win+H', 'unrecognized-chord']);
    const tags = Object.freeze({
        'windows:settings': Object.freeze([' control panel alternative ', '', 7]),
        'windows:file-explorer': '   browse my folders   ',
        'windows:voice-dictation': ['not shown'],
        'windows:unknown': 'not shown either',
    });
    const items = rows(occupied, tags);
    assert.deepEqual(items.find((row) => row.id === 'windows:settings').tags,
        ['system settings', 'preferences', 'control panel alternative']);
    assert.deepEqual(items.find((row) => row.id === 'windows:file-explorer').tags,
        ['browse files', 'open explorer', 'browse my folders']);
    assert.ok(!JSON.stringify(items).includes('not shown'));
    const original = rows([]);
    items[0].tags.push('mutated');
    items[0].keys.pop();
    assert.deepEqual(rows(null, null), original);
});

test('every row has its exact documented chord and approved action copy', () => {
    const source = readFileSync(join(__dirname, 'windows-shortcut-sources.md'), 'utf8');
    const notes = source.split('\n').filter((line) => line.startsWith('| `')).map((line) => {
        const [, id, , chord, action] = line.split('|').map((cell) => cell.trim());
        return ['windows:' + id.slice(1, -1), chord.split(' / ').map((key) => key
            .replace(/^Windows key\+/, 'Super+').replace(/ arrow$/, '').replace(/Spacebar$/, 'Space')
            .replace(/Period \(\.\)$/, '.').replace(/Semicolon \(;\)$/, ';')), action];
    });
    const editedCopy = {
        'show-desktop': 'Show or hide the desktop.',
        'switch-windows': 'Switch between open windows. Hold Alt and press Tab again to keep cycling.',
        'quick-link': 'Open the Quick Link menu, the same menu as right-clicking Start.',
        search: 'Open Windows Search.',
        'new-desktop': 'Create another virtual desktop.',
        'desktop-left': 'Switch to a virtual desktop on the left.',
        'desktop-right': 'Switch to a virtual desktop on the right.',
        'close-desktop': 'Close the virtual desktop you are using.',
        'explorer-address': 'In File Explorer, focus the address bar.',
        'explorer-parent': 'In File Explorer, move up one level in the folder path.',
        'explorer-new-folder': 'In File Explorer, create a new folder.',
        'explorer-new-tab': 'In File Explorer, open a new tab and switch to it.',
        'explorer-close-tab': 'In File Explorer, close the active tab, or the window if only one tab is open.',
        'explorer-rename': 'In File Explorer, rename the selected item.',
        'region-screenshot': 'Select a screen region to copy a screenshot to the clipboard.',
        'window-screenshot': 'Copy a screenshot of the active window to the clipboard.',
    };
    const actual = rows();
    assert.equal(notes.length, 33);
    assert.deepEqual(actual.map(({ id, keys, detail }) => [id, keys, detail]), notes.map(([id, keys, action]) =>
        [id, keys, 'Windows default: ' + (editedCopy[id.slice(8)] || action)]));
});

test('rows have the exact public shape, semantic headings, and no duplicate IDs or chords', () => {
    const all = rows();
    const chords = all.flatMap((row) => row.keys);
    assert.equal(new Set(ids(all)).size, all.length);
    assert.equal(chords.length, 34);
    assert.equal(new Set(chords.map((key) => key.toLowerCase())).size, chords.length);
    assert.deepEqual([...new Set(all.map((r) => r.group))], [
        'Windows · Desktop', 'Windows · Window layout', 'Windows · Virtual desktops',
        'Windows · File Explorer', 'Windows · Screen capture', 'Windows · Input',
    ]);
    for (const row of all) {
        assert.deepEqual(Object.keys(row).sort(), ['detail', 'group', 'id', 'keys', 'tags', 'title']);
        assert.ok(row.title.trim());
        assert.ok(row.tags.length && row.tags.every((tag) => typeof tag === 'string' && tag.trim()));
    }
});
