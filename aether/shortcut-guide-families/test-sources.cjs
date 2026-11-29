const test = require('node:test');
const assert = require('node:assert/strict');
const index = require('./ShortcutIndex');
const windows = require('./WindowsShortcuts');

const wm = (key, dispatcher, arg = '', modmask = 8, extra = {}) =>
    ({key, dispatcher, arg, modmask, release: false, submap: '', ...extra});
const shell = (keys, action, fields = {}) => ({keys, action, mechanism: 'hook', ...fields});

test('source scopes retain real binding origins even for identical actions', () => {
    const rows = index.build([
        wm('B', 'setlayout', 'bsp'), wm('W', 'aether', 'wallpaper next'),
        wm('D', 'global', 'caelestia:dashboard'), wm('Q', 'killactive')
    ].map(index.fromWm), [shell('Super+K', 'dispatch', {dispatch:'killactive'}),
        shell('Super+A','global',{name:'caelestia:dashboard'}),
        shell('Super+H','ipc',{target:'shortcutguide',function:'open'})],
        {'dispatch:setlayout bsp':['stack intent']});
    assert.deepEqual(rows.map(row => row.source), ['wm','wm','caelestia','aether','aether','aether']);
    assert.ok(index.scoped(rows,'caelestia')[0].keys.includes('Super+A'));
    assert.deepEqual(index.scoped(rows,'caelestia')[0].wmKeys,['Alt+D']);
    assert.deepEqual(index.search(rows, 'hyprland').length, 4);
    assert.equal(index.search(rows, 'stack intent')[0].keys[0], 'Alt+B');
    assert.equal(index.search(rows,'ve')[0].source,'wm');
    assert.equal(index.scoped(rows, 'windows').length, 0);
});

test('safe key projection keeps release, submap, mouse variants and actual alias collisions', () => {
    const binds = [wm('L','movefocus','right',64),wm('B','setlayout','dwindle',64),wm('b','minimize'),
        wm('b','swapsplit','',64,{release:true}), wm('mouse:272','movewindow','',64,{mouse:true}),
        wm('X','layoutmsg','togglesplit',64,{submap:'private-selector'})];
    const projected = index.wmVariants(binds,true).map(index.fromWm);
    const rows = index.build(projected,[],{});
    assert.deepEqual(rows.find(row => row.title === 'BSP layout').keys,['Super+B']);
    assert.deepEqual(rows.find(row => row.title === 'Focus right').keys,['Alt+L']);
    assert.deepEqual(rows.find(row => row.title === 'Flip layout horizontally').keys,['Super+B','Alt+B']);
    assert.match(rows.find(row => row.title === 'Flip layout horizontally').detail, /key release/);
    assert.deepEqual(rows.find(row => row.title === 'Drag to move window').keys,['Super+Left mouse drag','Alt+Left mouse drag']);
    assert.deepEqual(rows.find(row => row.title === 'Flip split axes').claimKeys,[]);
    assert.ok(!JSON.stringify(rows).includes('private-selector'));
});

test('documentation disappears only for a claimed chord; fallback and pass-through do not claim it', () => {
    const docs = rows => windows.rows(rows.flatMap(row => row.claimKeys),{});
    const reported = [wm('E','exec','explorer.exe private-argument',64)];
    const native = [shell('Super+H','ipc',{target:'shortcutguide',function:'open'}),
        shell('Super+W','native',{mechanism:'native'}),shell('Super+N','global',{name:'caelestia:sidebar',mechanism:'unavailable'})];
    const active = index.build(reported.map(index.fromWm),native,{});
    const fallback = index.build({binds:reported.map(index.fromWm),enabled:false},native,{});
    assert.ok(!docs(active).some(r => r.id === 'windows:file-explorer'));
    assert.ok(docs(fallback).some(r => r.id === 'windows:file-explorer'));
    assert.ok(docs(active).some(r => r.id === 'windows:widgets'));
    assert.ok(docs(active).some(r => r.id === 'windows:notifications'));
    assert.ok(!docs(active).some(r => r.id === 'windows:voice-dictation'));
    assert.ok(!JSON.stringify(active).includes('private-argument'));
    assert.equal(index.rowSource(docs(active)[0]), 'windows');
});
