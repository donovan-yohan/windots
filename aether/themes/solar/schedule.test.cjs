const { readFileSync } = require('node:fs');
const { join } = require('node:path');
const { runInNewContext } = require('node:vm');
const { test } = require('node:test');
const assert = require('node:assert/strict');

const file = join(__dirname, 'SolarSchedule.js');
const clock = {};
if (require('node:fs').existsSync(file))
    runInNewContext(readFileSync(file, 'utf8').replace(/^\.pragma library\s*/, ''), clock);

const at = text => Date.parse(text) / 1000;

test('Corner Lamp coordinates select the four phases, with changes at fade midpoints', () => {
    assert.equal(typeof clock.location, 'function', 'No Corner Lamp clock is available');
    const site = clock.location('\uFEFF43.6532,-79.3832\r\n'); // Public city-centre fixture.
    assert.ok(site);
    const day = clock.events(at('2026-06-29T12:00Z'), site);
    assert.ok(Math.abs(day.rise - at('2026-06-29T09:38Z')) < 240);
    assert.ok(Math.abs(day.set - at('2026-06-30T01:03Z')) < 240);
    const expected = [[day.rise - 2700, 3, 0], [day.rise + 2700, 0, 1],
        [day.set - 2700, 1, 2], [day.set + 2700, 2, 3]];
    for (const [boundary, before, after] of expected) {
        assert.equal(clock.slot(boundary - .001, site), before);
        assert.equal(clock.slot(boundary, site), after);
    }
    assert.equal(clock.slot(at('2026-06-30T00:15Z'), site), 1); // Before the sunset midpoint, after UTC rollover.
    assert.equal(clock.slot(at('2026-06-30T01:15Z'), site), 2);
});

test('reject missing and invalid coordinates, and use mean solar date across DST and leap day', () => {
    for (const invalid of ['', '1', '1,2,3', '1,2\n3,4', '66,0', '1,181', 'NaN,0', '0,', '0x2,4', ' '.repeat(129) + '1,2']) {
        assert.equal(clock.location(invalid), null, invalid);
        assert.equal(clock.slot(0, clock.location(invalid)), -1);
    }
    const toronto = clock.location('43.65,-79.38');
    const before = at('2026-03-08T01:59:59-05:00');
    const after = at('2026-03-08T03:00:00-04:00');
    assert.equal(clock.events(before, toronto).rise, clock.events(after, toronto).rise);
    const tokyo = clock.location('35.6762,139.6503');
    assert.equal(clock.events(at('2028-02-28T18:00Z'), tokyo).rise,
        clock.events(at('2028-02-29T00:00Z'), tokyo).rise);
    for (const site of [clock.location('65,180'), clock.location('-65,-180')]) {
        const day = clock.events(at('2026-12-21T12:00Z'), site);
        const phases = clock.boundaries(day);
        assert.ok(phases.every((v, i) => v > (i ? phases[i - 1] : day.start) && v < day.start + 86400));
    }
});

test('all four dark schemes keep their opaque text and control contrast', () => {
    function luminance(hex) {
        const [r, g, b] = hex.match(/../g).map(x => parseInt(x, 16) / 255)
            .map(x => x <= 0.04045 ? x / 12.92 : ((x + 0.055) / 1.055) ** 2.4);
        return 0.2126 * r + 0.7152 * g + 0.0722 * b;
    }
    const pairs = [['onBackground', 'background'], ['onSurfaceVariant', 'surfaceVariant'],
        ...['surface', 'surfaceContainerLowest', 'surfaceContainerLow', 'surfaceContainer',
            'surfaceContainerHigh', 'surfaceContainerHighest', 'surfaceBright'].map(x => ['onSurface', x])];
    for (const role of ['Primary', 'Secondary', 'Tertiary', 'Error', 'Success']) {
        const fill = role[0].toLowerCase() + role.slice(1);
        pairs.push([`on${role}`, fill], [`on${role}Container`, `${fill}Container`]);
    }
    for (const file of ['lilac-sunrise', '../forest-mist-dark', 'ember-sunset', 'ink-night']) {
        const {name, mode, colours} = JSON.parse(readFileSync(join(__dirname, `${file}.json`), 'utf8'));
        assert.equal(mode, 'dark');
        for (const [ink, fill] of pairs) {
            const [a, b] = [colours[ink], colours[fill]].map(luminance);
            const contrast = (Math.max(a, b) + 0.05) / (Math.min(a, b) + 0.05);
            assert.ok(contrast >= 4.5, `${name}: ${ink}/${fill} is ${contrast.toFixed(2)}:1`);
        }
    }
});
