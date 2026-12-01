// QML: import "ShortcutIndex.js" as ShortcutIndex
// build(hypr, native, localTags) returns { id, group, title, detail, keys: string[], tags: string[] } rows.
// hypr: an available inventory array, or { binds, enabled, shadowedKeys? }. Set enabled from
// the actual owner; HyprConf.enabled describes only the shell hook, not a separate WM.
// native: Win.Hotkeys.binds. localTags: optional map of row id -> trusted phrase or phrase array.
// Rows consolidate alternate chords for one action/status. Same chord can trigger different actions.
// For an enabled Hypr inventory, omit only unscoped chords explicitly reported as shadowed by the
// same owner. For a disabled inventory, retain all configured chords with an inactive label.
// No action payload, source path or untrusted description is passed to the view or search.

var groupOrder = ['Layout', 'Focus', 'Windows', 'Workspaces', 'Apps', 'Shell', 'Wallpaper', 'Session', 'System', 'Other'];
var sourceOrder = ['wm', 'caelestia', 'aether', 'windows'];
var sourceLabels = {wm: 'AetherWM', caelestia: 'Caelestia', aether: 'Aether', windows: 'Windows'};

function rowSource(row) { return row.source || (row.id.indexOf('windows:') === 0 ? 'windows' : 'aether'); }
function sourceLabel(source) { return sourceLabels[source] || 'All'; }
function scoped(rows, source) {
    return sequence(rows).filter(function(row) { return source === 'all' || rowSource(row) === source; });
}

// Static help is presentation only, never part of the reported/claimed binding inventory.
function withWorkspaceHelp(cards) {
    return sequence(cards).concat({
        id: 'wm:help:new-workspace', source: 'wm', group: 'Workspaces',
        title: 'Create an AetherWM workspace',
        detail: 'Terminal command: aetherwmc.exe new-workspace\nAdds a workspace on the focused monitor and switches to it.',
        keys: [], tags: ['new workspace', 'add workspace', 'create workspace', 'add aether workspace',
            'aether workspace', 'aetherwmc.exe new-workspace']
    });
}

function actionSource(bind, spec, isHypr) {
    if (text(bind.name).indexOf('caelestia:') === 0 || spec.id === 'ipc:drawers.toggle:launcher') return 'caelestia';
    if (spec.id.indexOf('dispatch:aether ') === 0) return 'aether';
    return isHypr ? 'wm' : 'aether';
}

function text(value) { return typeof value === 'string' ? value.trim() : ''; }
function words(value) { return text(value).toLowerCase().replace(/[^a-z0-9]+/g, ' ').trim(); }
function own(obj, key) { return Object.prototype.hasOwnProperty.call(obj, key); }
function meta(group, title, detail, tags) { return { group: group, title: title, detail: detail, tags: tags || [] }; }
// Qt can expose QVariantList/QStringList as array-like objects rather than Arrays.
function isSequence(value) { return value !== null && typeof value === 'object' && typeof value.length === 'number'; }
function sequence(value) {
    var out = [];
    if (isSequence(value)) for (var i = 0; i < value.length; i++) out.push(value[i]);
    return out;
}

// Direct WM binds are reported before --hyprland-alt expansion. Match binds.rs's
// modifier, case-insensitive key, submap and press/release collision rule.
function wmVariants(rows, altEnabled) {
    rows = sequence(rows);
    var admitted = rows.slice();
    if (altEnabled) rows.forEach(function(row) {
        if (!(row.modmask & 64) || (row.modmask & 8)) return;
        var mask = (row.modmask & ~64) | 8;
        var taken = rows.some(function(base) {
            return base.modmask === mask && base.key.toLowerCase() === row.key.toLowerCase()
                && base.submap === row.submap && base.release === row.release;
        });
        if (!taken) admitted.push(Object.assign({}, row, { modmask: mask }));
    });
    return admitted.filter(function(row) { return !(row.modmask & 64) || row.key.toLowerCase() !== 'l'; });
}

function fromWm(row) {
    var mods = [[64,'Super'],[4,'Ctrl'],[8,'Alt'],[1,'Shift'],[2,'CapsLock'],[16,'Mod2'],[32,'Mod3'],[128,'Mod5']]
        .filter(function(pair) { return row.modmask & pair[0]; }).map(function(pair) { return pair[1]; });
    var key = row.key.toLowerCase();
    var alias = {'mouse:272':'Left mouse drag', 'mouse:273':'Right mouse drag'};
    var command = text(row.arg);
    var dispatcher = row.dispatcher;
    var launch = dispatcher === 'exec' || dispatcher === 'execr';
    return { keys: mods.concat(own(alias, key) ? alias[key] : (row.key.charAt(0).toUpperCase() + row.key.substring(1))).join('+'),
        submap: row.submap, mouse: row.mouse, onRelease: row.release,
        action: launch ? 'exec' : dispatcher === 'global' ? 'global' : 'dispatch',
        dispatch: launch ? '' : (dispatcher + ' ' + command).trim(),
        name: dispatcher === 'global' ? command : '', command: launch ? command : '' };
}

var dispatchInfo = {
    'setlayout bsp': meta('Layout', 'BSP layout', 'Tile with recursive splits. A vertical stack is not guaranteed.', ['put windows vertically', 'stack windows vertically', 'arrange windows vertically', 'vertical tiling', 'vertical split', 'one above the other', 'top and bottom', 'binary space partition']),
    'setlayout scrolling': meta('Layout', 'Scrolling layout', 'Switch to horizontal columns that scroll, with windows side by side.', ['side by side', 'put windows side by side', 'put windows horizontally', 'arrange windows horizontally', 'horizontal tiling', 'horizontal split', 'horizontal columns']),
    'setlayout verticalstack': meta('Layout', 'Vertical stack layout', 'Tile windows in the vertical stack layout.', ['vertical stack', 'master layout']),
    'setlayout columns': meta('Layout', 'Columns layout', 'Tile windows in columns that share the display.', ['columns', 'tile side by side']),
    'setlayout rows': meta('Layout', 'Rows layout', 'Tile windows in rows, one above another.', ['rows', 'stack vertically']),
    'setlayout grid': meta('Layout', 'Grid layout', 'Tile windows in a grid.', ['grid', 'tile grid']),
    'togglesplit': meta('Layout', 'Flip split axes', 'Flip the horizontal and vertical axes of the current layout.', ['flip splits', 'change split direction']),
    'swapsplit': meta('Layout', 'Flip layout horizontally', 'Mirror the current layout left to right.', ['mirror layout']),
    'minimize': meta('Windows', 'Minimize focused window', 'Minimize the active window.', ['hide focused window']),
    'killactive': meta('Windows', 'Close focused window', 'Close the active window.', ['close window', 'quit focused window', 'kill active window']),
    'togglefloating': meta('Windows', 'Toggle floating window', 'Switch the focused window between tiled and floating.', ['float window', 'untile window', 'tile window']),
    'fullscreen 1': meta('Windows', 'Toggle monocle / fullscreen mode 1', 'Toggle single-window monocle mode in AetherWM.', ['fullscreen', 'monocle', 'hide other windows']),
    'fullscreen 0': meta('Windows', 'Toggle maximize / fullscreen mode 0', 'Toggle maximization of the focused window in AetherWM.', ['maximize window', 'restore window size']),
    'forcerendererreload': meta('Layout', 'Retile windows', 'Reapply the current window arrangement.', ['refresh layout', 'refresh tiling', 'renderer reload']),
    'overview': meta('Workspaces', 'Open workspace overview',
        'Toggle the workspace overview. In AetherWM builds with overview drag, drag a tiled window preview onto an inactive workspace card to send it there without switching workspaces. Only ordinary unlocked, single-window tiles can be moved this way.',
        ['workspace overview', 'see all workspaces', 'overview drag', 'drag window to another workspace', 'drag tiled window', 'inactive workspace card']),
    'togglespecialworkspace magic': meta('Workspaces', 'Toggle magic scratchpad', 'Show or hide the special workspace named magic.', ['scratchpad', 'special workspace', 'toggle scratchpad']),
    'aether wallpaper next': meta('Wallpaper', 'Next wallpaper', 'Switch to the next wallpaper.', ['change wallpaper', 'next background']),
    'aether wallpaper random': meta('Wallpaper', 'Random wallpaper', 'Switch to a randomly selected wallpaper.', ['shuffle wallpaper', 'random background'])
};

var globals = {
    launcher: meta('Apps', 'App launcher', 'Open or close the app launcher.', ['launch app', 'find apps', 'open launcher']),
    dashboard: meta('Shell', 'Dashboard', 'Toggle the dashboard.'),
    sidebar: meta('Shell', 'Sidebar', 'Toggle the sidebar.'),
    utilities: meta('Shell', 'Utilities', 'Toggle the utilities drawer.'),
    nexus: meta('Shell', 'Nexus settings', 'Open or close Nexus settings.', ['settings', 'open settings']),
    nexusAether: meta('Shell', 'Aether settings in Nexus', 'Open or close the Aether section of Nexus.', ['aether settings', 'window manager settings']),
    wallpicker: meta('Wallpaper', 'Wallpaper picker', 'Open or close the wallpaper picker.', ['choose wallpaper', 'pick background']),
    session: meta('Session', 'Session menu', 'Open or close the session menu.', ['power menu', 'log out', 'restart menu']),
    lock: meta('Session', 'Lock screen', 'Lock the session.', ['lock computer', 'lock pc']),
    switcher: meta('Focus', 'Window switcher: forward', 'Step forward through the window switcher.', ['switch window', 'next app', 'next window', 'alt tab']),
    switcherBack: meta('Focus', 'Window switcher: backward', 'Step backward through the window switcher.', ['switch window backward', 'previous window', 'previous app']),
    taskview: meta('Workspaces', 'Task view', 'Open or close task view.', ['task view', 'virtual desktops'])
};

function dispatchMeta(payload) {
    var key = payload.toLowerCase().replace(/\s+/g, ' ');
    var aliases = {'setlayout dwindle':'setlayout bsp', 'setlayout master':'setlayout verticalstack',
        'setlayout vstack':'setlayout verticalstack', 'layoutmsg togglesplit':'togglesplit', 'hyprexpo:expo':'overview',
        'layoutmsg cyclenext':'cyclenext', 'layoutmsg cycleprev':'cyclenext prev'};
    key = own(aliases, key) ? aliases[key] : key;
    var m, direction, info = own(dispatchInfo, key) ? dispatchInfo[key] : null;
    if (!info && (m = /^(movefocus|swapwindow|movewindow) (left|right|up|down|top|bottom|t|b)$/.exec(key))) {
        key = m[1] + ' ' + ({left:'l', right:'r', up:'u', down:'d', top:'u', bottom:'d', t:'u', b:'d'})[m[2]];
    }
    if (!info && (m = /^(cyclenext|swapnext)(?: (prev))?$/.exec(key))) {
        direction = m[2] ? 'previous' : 'next';
        info = m[1] === 'cyclenext' ? meta('Focus', 'Focus ' + direction + ' window', 'Cycle focus within the current workspace.')
            : meta('Windows', 'Swap with ' + direction + ' window', 'Reorder the focused window within the current workspace.');
    }
    if (!info && (m = /^(movefocus|swapwindow|movewindow) ([lrud])$/.exec(key))) {
        direction = { l: 'left', r: 'right', u: 'up', d: 'down' }[m[2]];
        if (m[1] === 'movefocus') info = meta('Focus', 'Focus ' + direction, 'Focus the window to the ' + { l: 'left', r: 'right', u: 'top', d: 'bottom' }[m[2]] + '.', ['move focus ' + direction, 'select window ' + direction]);
        else info = meta('Windows', (m[1] === 'swapwindow' ? 'Swap window ' : 'Move window ') + direction, 'Move the focused window in the selected direction.', ['move window ' + direction, 'swap window ' + direction]);
    }
    if (!info && (m = /^(workspace|movetoworkspace|movetoworkspacesilent) ([1-9][0-9]{0,3})$/.exec(key))) {
        var n = m[2];
        if (m[1] === 'workspace') info = meta('Workspaces', 'Switch to workspace ' + n, 'Focus workspace ' + n + '.', ['switch workspace ' + n, 'go to workspace ' + n, 'desktop ' + n]);
        else if (m[1] === 'movetoworkspacesilent') info = meta('Workspaces', 'Send window to workspace ' + n, 'Move the focused window without switching workspaces.', ['send window to workspace ' + n, 'move window to workspace ' + n]);
        else info = meta('Workspaces', 'Move window to workspace ' + n, 'Move the focused window to workspace ' + n + '.', ['send window to workspace ' + n, 'move app to desktop ' + n]);
    }
    if (!info && (m = /^resizeactive (-?[0-9]{1,4}) (-?[0-9]{1,4})$/.exec(key))) {
        var x = Number(m[1]), y = Number(m[2]);
        if ((x === 0) !== (y === 0)) {
            direction = x ? (x < 0 ? 'left' : 'right') : (y < 0 ? 'up' : 'down');
            info = meta('Windows', 'Resize window ' + direction, 'Resize the focused window by ' + Math.abs(x || y) + ' px along the ' + (x ? 'horizontal' : 'vertical') + ' axis.', ['resize ' + direction]);
        }
    }
    // Only recognized dispatch selectors/arguments are legal to display or index.
    return info ? { id: 'dispatch:' + key, info: info, literal: key } : null;
}

// Opaque deterministic discriminator, not encryption. Used only to keep private input out of
// identifiers and to preserve separate actions/remaps; no raw payload is ever returned.
function opaque(value) {
    var a = 2166136261, b = 5381;
    for (var i = 0; i < value.length; i++) {
        var code = value.charCodeAt(i);
        a = Math.imul(a ^ code, 16777619);
        b = Math.imul(b, 33) ^ code;
    }
    return (a >>> 0).toString(36) + '-' + (b >>> 0).toString(36);
}

function describe(bind) {
    var action = text(bind.action).toLowerCase();
    var dispatcher = text(bind.dispatcher);
    var args = sequence(bind.args).map(function(v) { return String(v); });
    var request = text(bind.dispatch) || (dispatcher === 'lua' ? text(bind.args) : (dispatcher + ' ' + text(bind.args)).trim());
    var command = text(bind.command) || (dispatcher === 'exec' ? text(bind.args) : '');
    var name = text(bind.name) || (dispatcher === 'global' ? text(bind.args) : '');
    if (!action && dispatcher) action = dispatcher === 'exec' || dispatcher === 'global' ? dispatcher : 'dispatch';
    if (action === 'dispatch') {
        if (bind.mouse && request === 'movewindow') return { id: 'dispatch:mouse-movewindow', info: meta('Windows', 'Drag to move window', 'Hold the configured mouse chord and drag the window.', ['mouse move window', 'drag window']) };
        if (bind.mouse && request === 'resizewindow') return { id: 'dispatch:mouse-resizewindow', info: meta('Windows', 'Drag to resize window', 'Hold the configured mouse chord and drag to resize the window.', ['mouse resize window', 'resize by dragging']) };
        return dispatchMeta(request) || { id: 'dispatch:configured-' + opaque(request), info: meta('Other', 'Configured window-manager action', 'The dispatcher arguments are not displayed.') };
    }
    if (action === 'exec') {
        var info = null;
        if (/^(wt(?:\.exe)?|windowsterminal\.exe)$/i.test(command)) info = meta('Apps', 'Open Windows Terminal', 'Launch Windows Terminal.', ['terminal', 'open terminal', 'command line']);
        // Identify only an allowlisted leading executable. Never parse or display its arguments.
        if (/^(?:"(?:[^"\r\n]*[\\/])?explorer\.exe"|(?:[^\s"&|<>]*[\\/])?explorer(?:\.exe)?)(?:\s|$)/i.test(command)) info = meta('Apps', 'Open File Explorer', 'Launch Windows File Explorer with configured arguments.', ['file explorer', 'open explorer', 'browse files']);
        return { id: 'exec:' + opaque(command || text(bind.description)), info: info || meta('Apps', 'Run configured command', 'Command text is hidden to protect private arguments.', ['custom command']) };
    }
    if (action === 'global') {
        var globalKey = name.indexOf('caelestia:') === 0 ? name.slice(10) : '';
        if (globalKey && own(globals, globalKey)) return { id: 'global:caelestia:' + globalKey, info: globals[globalKey], literal: name };
        return { id: 'global:configured-' + opaque(name), info: meta('Shell', 'Configured shell action', 'The shell action is not recognized by the guide.') };
    }
    if (action === 'ipc') {
        if (bind.target === 'shortcutguide' && bind.function === 'open' && !args.length) {
            return { id: 'ipc:shortcutguide.open', info: meta('Shell', 'Keyboard shortcuts', 'Open this searchable shortcut guide.', ['keybindings', 'hotkeys', 'help', 'shortcut guide']) };
        }
        if (bind.target === 'drawers' && bind.function === 'toggle' && args.length === 1 && args[0] === 'launcher') {
            return { id: 'ipc:drawers.toggle:launcher', info: globals.launcher, literal: 'drawers toggle launcher' };
        }
        return { id: 'ipc:configured-' + opaque(JSON.stringify([bind.target, bind.function, args])), info: meta('Shell', 'Configured shell IPC action', 'Target, function and arguments are not displayed.') };
    }
    if (action === 'reload') return { id: 'reload', info: meta('System', 'Reload shell hotkeys', 'Reload the Windows shell hotkey configuration.', ['reload shortcuts', 'reload keybindings']), literal: 'reload' };
    if (action === 'key') return { id: 'key:' + opaque(text(bind.key) || text(bind.description)), info: meta('System', 'Send a key', 'Send the configured replacement key.') };
    if (action === 'native') return { id: 'native', info: meta('System', 'Windows key handling', 'This chord is passed through to Windows; no shell action is registered.', ['native shortcut', 'pass through']) };
    return { id: 'other:' + opaque(action + '\n' + text(bind.description)), info: meta('Other', 'Unrecognized shortcut action', 'This binding is retained without exposing its payload.') };
}

function chordKey(value) {
    var normalized = text(value).toLowerCase().replace(/\s*\+\s*/g, '+');
    var parts = normalized.split('+');
    if (!parts.every(function(p) { return p.length > 0; })) return normalized;
    var key = parts.pop();
    if (key === 'enter') key = 'return';
    if (key === 'esc') key = 'escape';
    var names = { control: 'ctrl', windows: 'super', win: 'super', meta: 'super' };
    var order = ['super', 'ctrl', 'alt', 'shift'];
    var mods = parts.map(function(m) { return own(names, m) ? names[m] : m; });
    if (!mods.every(function(m) { return order.indexOf(m) >= 0; })) return normalized;
    return mods.sort(function(a, b) { return order.indexOf(a) - order.indexOf(b); }).concat(key).join('+');
}

function build(hypr, native, localTags) {
    var settings = isSequence(hypr) ? { binds: hypr, enabled: true } : (hypr || {});
    var rows = [], byId = Object.create(null), seenKeys = Object.create(null);
    var shadowed = sequence(settings.shadowedKeys).map(chordKey);
    function ingest(bind, isHypr) {
        if (!bind) return;
        var keys = (isSequence(bind.keys) ? sequence(bind.keys).map(text) : [text(bind.keys)]).filter(Boolean);
        var submap = text(bind.submap), mechanism = text(bind.mechanism).toLowerCase();
        var released = bind.onRelease === true || (typeof bind.flags === 'string' && bind.flags.indexOf('r') >= 0);
        var inactive = isHypr && settings.enabled === false ? 'From Hyprland config.' :
            (bind.disabled === true || mechanism === 'unavailable' || mechanism === 'none') ? 'Inactive — this owner has no active registration for the shortcut.' : '';
        if (isHypr && !inactive && !submap) keys = keys.filter(function(k) { return shadowed.indexOf(chordKey(k)) < 0; });
        if (!keys.length) return;
        var spec = describe(bind), info = spec.info;
        var source = actionSource(bind, spec, isHypr);
        var baseId = spec.id + (submap ? '/submap-' + opaque(submap) : '') + (released ? '/release' : '');
        var legacy = baseId + (inactive ? (isHypr ? '/configured' : '/unavailable') : '');
        var id = source + ':' + legacy;
        var alias = localTags && own(localTags, id) ? localTags[id] : localTags && own(localTags, legacy) ? localTags[legacy]
            : localTags && own(localTags, baseId) ? localTags[baseId] : [];
        var row = byId[id];
        if (!row) {
            var tags = info.tags.concat(spec.literal || [], sourceLabel(source),
                isSequence(alias) ? sequence(alias) : [alias]).map(text).filter(Boolean);
            var detail = [inactive, submap ? 'Only available in its configured submap.' : '', released ? 'Triggers on key release.' : '', info.detail].filter(Boolean).join(' ');
            row = { id: id, source: source, group: info.group, title: info.title, detail: detail, keys: [], tags: tags,
                wmKeys: [], claimKeys: [] };
            byId[id] = row;
            seenKeys[id] = Object.create(null);
            rows.push(row);
        }
        if (isHypr) ['AetherWM', 'Hyprland'].forEach(function(tag) {
            if (row.tags.indexOf(tag) < 0) row.tags.push(tag);
        });
        keys.forEach(function(key) {
            var canonical = chordKey(key);
            if (!own(seenKeys[id], canonical)) { row.keys.push(key); seenKeys[id][canonical] = true; }
            if (isHypr && row.wmKeys.indexOf(key) < 0) row.wmKeys.push(key);
            if (!inactive && !submap && bind.action !== 'native' && mechanism !== 'native' && row.claimKeys.indexOf(key) < 0) row.claimKeys.push(key);
        });
    }
    // Prefer the spelling from Win.Hotkeys.binds when an identity and chord are duplicated.
    sequence(native).forEach(function(b) { ingest(b, false); });
    sequence(settings.binds).forEach(function(b) { ingest(b, true); });
    return rows.sort(function(a, b) {
        return sourceOrder.indexOf(a.source) - sourceOrder.indexOf(b.source) || groupOrder.indexOf(a.group) - groupOrder.indexOf(b.group) ||
            (a.title < b.title ? -1 : a.title > b.title ? 1 : a.id < b.id ? -1 : a.id > b.id ? 1 : 0);
    });
}

function search(rows, query) {
    rows = sequence(rows);
    var raw = text(query);
    if (!raw) return rows.slice();
    var q = words(raw);
    if (!q || /\b(?:not|never|don t|without)\b/.test(q)) return [];
    var chord = chordKey(raw);
    var noise = /^(?:how|do|i|can|could|please|my|the|a|an|to|key|keys|shortcut|for|what|is)$/;
    var terms = q.split(' ').filter(function(t, i, all) { return i === all.length - 1 || !noise.test(t); });
    var intent = terms.join(' ');
    function scoreRow(row) {
        var exactChord = row.keys.some(function(k) { return chordKey(k) === chord; });
        var title = words(row.title), group = words(row.group), tags = row.tags.map(words);
        var fields = [title, group].concat(tags);
        var vocabulary = fields.join(' ').split(' ');
        var score = exactChord ? 1000 : title === q ? 500 : tags.indexOf(q) >= 0 ? 450 :
            intent && tags.indexOf(intent) >= 0 ? 420 : group === q ? 350 : 0;
        if (!score && raw.indexOf('+') >= 0) return 0;
        if (!score && terms.length && terms.every(function(t, i) {
            return vocabulary.some(function(w) { return w === t || (i === terms.length - 1 && w.indexOf(t) === 0 && !/^[0-9]+$/.test(t)); });
        })) {
            var leading = [title].concat(tags).some(function(field) { return field.indexOf(intent) === 0; });
            score = 100 + (leading ? 20 : 0) + (vocabulary.indexOf(terms[terms.length - 1]) >= 0 ? 5 : 0);
        }
        if (score && (/\/configured$|\/unavailable$/).test(row.id)) score -= 10;
        return score;
    }
    return rows.map(function(row, index) {
        // Score each real variant independently so words from unrelated variants
        // can't form a phantom match. The card still shows the whole family.
        var score = scoreRow(row);
        if (row.members) row.members.forEach(function(member) { score = Math.max(score, scoreRow(member)); });
        return { row: row, index: index, score: score };
    }).filter(function(item) { return item.score > 0; }).sort(function(a, b) {
        return b.score - a.score || a.index - b.index;
    }).map(function(item) { return item.row; });
}

if (typeof module !== 'undefined') module.exports = {build, search, scoped, rowSource, sourceLabel, wmVariants, fromWm, withWorkspaceHelp};
