const test = require('node:test');
const assert = require('node:assert/strict');
const {pack, windowed} = require('./Masonry.js');
const rows = Array.from({length: 240}, (_, rank) => ({id: String(rank), height: 75 + (rank * 71) % 121}));
const layout = (rows, columns) => pack(rows, columns, 240, 16, row => row.height);

test('fills the shortest column continuously, with stable left-to-right ties and no category reset', () => {
    for (const columns of [1, 2, 4, 8, 12]) {
        const plan = layout(rows, columns);
        const ends = Array(columns).fill(0);
        rows.forEach(row => {
            const tile = plan.byId[row.id];
            const lane = ends.indexOf(Math.min(...ends));
            assert.equal(tile.x, lane * 256);
            assert.equal(tile.y, ends[lane]);
            assert.equal(tile.height, row.height);
            ends[lane] += row.height + 16;
        });
        assert.equal(plan.height, Math.max(...ends) - 16);
        assert.equal(layout([], columns).height, 0);
        const prefix = layout(rows.slice(0, 19), columns);
        assert.deepEqual(Object.values(prefix.byId), rows.slice(0, 19).map(row => plan.byId[row.id]));
    }
});

test('viewport window agrees with exhaustive intersection, including bottom and exact edges', () => {
    const plan = layout(rows, 3);
    const tiles = Object.values(plan.byId);
    for (let top = -25; top <= plan.height + 130; top += 101) {
        const visible = windowed(plan, top, top + 620);
        assert.deepEqual(visible, tiles.filter(tile => tile.y + tile.height > top && tile.y < top + 620));
        assert.ok(visible.length < 30, 'window is bounded independently of the catalog');
    }
    const tile = plan.byId['0'];
    assert.ok(!windowed(plan, tile.height, tile.height + 40).includes(tile));
    assert.ok(windowed(plan, plan.height - 1, plan.height).some(tile => tile.y + tile.height === plan.height));
});
