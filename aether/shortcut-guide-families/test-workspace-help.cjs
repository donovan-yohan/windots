const test = require('node:test');
const assert = require('node:assert/strict');
const index = require('./ShortcutIndex');
const families = require('./ShortcutFamilies');
const windows = require('./WindowsShortcuts');

function guideCards(wm = [], native = []) {
    const rows = index.build(wm, native, {});
    return index.withWorkspaceHelp(families.collapse(rows))
        .concat(families.collapse(windows.rows(rows.flatMap(row => row.claimKeys), {})));
}

test('workspace creation queries lead to a manual AetherWM terminal command, not a chord', () => {
    const cards = guideCards();
    for (const query of ['new workspace', 'add workspace', 'how do I create a workspace', 'aetherwmc.exe new-workspace']) {
        const [tip] = index.search(cards, query);
        assert.equal(tip?.title, 'Create an AetherWM workspace', query);
        assert.equal(tip.group, 'Workspaces');
        assert.equal(index.rowSource(tip), 'wm');
        assert.deepEqual(tip.keys, []);
        assert.match(tip.detail, /Terminal command: aetherwmc\.exe new-workspace/);
        assert.match(tip.detail, /adds a workspace on the focused monitor and switches to it/i);
    }
    assert.equal(index.search(index.scoped(cards, 'wm'), 'add workspace')[0].title, 'Create an AetherWM workspace');
    assert.equal(index.search(index.scoped(cards, 'windows'), 'add workspace')[0].id, 'windows:new-desktop');
});

test('Windows virtual desktop keeps its own exact chord and title matches', () => {
    const cards = guideCards();
    for (const query of ['Win+Ctrl+D', 'Create virtual desktop', 'new desktop']) {
        const [row] = index.search(cards, query);
        assert.equal(row.id, 'windows:new-desktop', query);
        assert.deepEqual(row.keys, ['Super+Ctrl+D']);
    }
});

test('overview drag help adds no binding and keeps the reported overview chord', () => {
    const wm = index.fromWm({key: 'O', dispatcher: 'overview', modmask: 64});
    const [overview] = index.search(guideCards([wm]), 'workspace overview');
    assert.equal(overview.title, 'Open workspace overview');
    assert.equal(overview.source, 'wm');
    assert.deepEqual(overview.keys, ['Super+O']);
    assert.deepEqual(overview.wmKeys, ['Super+O']);
    assert.deepEqual(overview.claimKeys, ['Super+O']);
    assert.match(overview.detail, /AetherWM builds with overview drag/i);
    assert.match(overview.detail, /drag a tiled window (?:preview )?onto an inactive workspace card/i);
    assert.match(overview.detail, /without switching workspaces/i);
    assert.equal(index.search(guideCards([wm]), 'Win+O')[0].id, overview.id);
    for (const query of ['overview drag', 'drag window to another workspace', 'drag tiled window', 'inactive workspace card']) {
        assert.equal(index.search(guideCards([wm]), query)[0]?.id, overview.id, query);
        assert.deepEqual(index.search(guideCards(), query), [], query);
    }
});
