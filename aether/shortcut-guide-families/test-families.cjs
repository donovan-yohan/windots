const test = require('node:test');
const assert = require('node:assert/strict');
const Index = require('./ShortcutIndex');
const Windows = require('./WindowsShortcuts');
const {collapse} = require('./ShortcutFamilies');
const dispatch = (keys, command, more={}) => ({action:'dispatch',keys,dispatch:command,...more});
const build = (wm, native=[], tags={}) => Index.build(wm,native,tags);

test('workspace switch, move and send group independently; numbers and aliases stay searchable', () => {
    const wm = Array.from({length:5},(_,i) => i+1).flatMap(n => [
        dispatch(`Alt+${n}`, `workspace ${n}`), dispatch(`Super+${n}`, `workspace ${n}`),
        dispatch(`Alt+Shift+${n}`, `movetoworkspace ${n}`),dispatch(`Ctrl+Shift+${n}`, `movetoworkspacesilent ${n}`)]);
    const before = build(wm,[],{'dispatch:workspace 4':['blue square']});
    const rows = collapse(before);
    assert.equal(before.length,15);
    assert.equal(rows.length,3);
    assert.deepEqual(rows.map(r=>[r.title,r.keyDisplay]),[
        ['Move window to workspace','Alt + Shift + 1–5'],['Send window to workspace','Ctrl + Shift + 1–5'],
        ['Switch to workspace','Alt + 1–5  /  Win + 1–5']]);
    const card = rows[2];
    assert.equal(Index.search(rows,'switch to workspace 4')[0],card);
    assert.equal(Index.search(rows,'Win+4')[0],card);
    assert.equal(Index.search(rows,'blue square')[0],card);
    assert.equal(Index.search(rows,'switch to workspace 6').length,0);
    assert.equal(Index.search(rows,'Win+6').length,0);
    assert.deepEqual(rows.flatMap(r=>r.wmKeys).sort(),before.flatMap(r=>r.wmKeys).sort());
});

test('no shorthand range implies missing, irregular or unbound chords', () => {
    const group = (items) => collapse(build(items))[0];
    const one = dispatch('Alt+1','workspace 1');
    const cases = [
        [[one,dispatch('Alt+3','workspace 3')],['Workspace 1: Alt + 1','Workspace 3: Alt + 3']],
        [[one,dispatch('Ctrl+2','workspace 2')],['Workspace 1: Alt + 1','Workspace 2: Ctrl + 2']],
        [[one,dispatch('Alt+F2','workspace 2')],['Workspace 1: Alt + 1','Workspace 2: Alt + F2']],
        [[one,dispatch('Alt+2','workspace 2'),dispatch('Win+2','workspace 2')],['Workspace 1: Alt + 1','Workspace 2: Alt + 2  /  Win + 2']]];
    for (const [binds,lines] of cases) assert.deepEqual(group(binds).keyDisplay.split('\n'),lines);
    assert.equal(group([one]).title,'Switch to workspace 1');
});

test('directional verbs, amounts, source, release, submaps and fallback remain distinct', () => {
    const wm = [dispatch('Alt+H','movefocus l'),dispatch('Alt+L','movefocus r'),
        dispatch('Alt+Shift+H','swapwindow l'),dispatch('Alt+Shift+L','swapwindow r'),
        dispatch('Ctrl+Left','resizeactive -40 0'),dispatch('Ctrl+Right','resizeactive 60 0'),
        dispatch('Alt+Up','movefocus u',{onRelease:true}),dispatch('Alt+Down','movefocus d',{submap:'private'})];
    const before = build(wm,[dispatch('F2','movefocus up')]);
    const rows = collapse(before);
    assert.equal(rows.length,6);
    assert.equal(rows.find(row=>row.title==='Focus a window').keyDisplay,'Left: Alt + H\nRight: Alt + L');
    assert.equal(rows.find(row=>row.title==='Resize a window').keyDisplay,'Left · 40 px: Ctrl + Left\nRight · 60 px: Ctrl + Right');
    assert.equal(Index.search(rows, 'focus right')[0].title,'Focus a window');
    assert.equal(Index.search(rows,'focus left right').length,0);
    assert.equal(rows.find(r=>r.keys[0]==='Alt+Up').title, 'Focus up');
    const inactive = collapse(Index.build({binds:wm,enabled:false},[],{}));
    assert.match(inactive.find(r=>r.title==='Focus a window').detail,/From Hyprland config/);
    assert.deepEqual(rows.flatMap(row=>row.members ?? [row]).map(r=>r.id).sort(),before.map(r=>r.id).sort());
});

test('stock and shell families preserve different operations', () => {
    const windows = collapse(Windows.rows(['Super+Left','Super+Right'],{}));
    const snap = windows.find(row=>row.title==='Snap a window');
    assert.match(snap.detail,/Windows default/);
    assert.equal(snap.keyDisplay,'Top: Win + Alt + Up\nBottom: Win + Alt + Down');
    assert.ok(!Index.search(windows,'Win+Left').length);
    assert.ok(windows.find(row=>row.title==='Open a new Explorer tab'));
    assert.ok(windows.find(row=>row.title==='Close an Explorer tab'));
    const shell = collapse(build([], [
        {keys:'Super',onRelease:true,action:'global',name:'caelestia:launcher'},
        {keys:'Ctrl+Alt+Space',action:'ipc',target:'drawers',function:'toggle',args:['launcher']},
        {keys:'Alt+Tab',action:'global',name:'caelestia:switcher'},
        {keys:'Alt+Shift+Tab',action:'global',name:'caelestia:switcherBack'}]));
    assert.equal(shell.length,2);
    assert.equal(shell.find(row=>row.title==='App launcher').keyDisplay,'On release: Win\nOn press: Ctrl + Alt + Space');
    assert.equal(shell.find(row=>row.title==='Window switcher').keyDisplay,'Forward: Alt + Tab\nBackward: Alt + Shift + Tab');
});
