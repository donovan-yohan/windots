// Presentation only: keep the real action and chord inventory underneath family cards.
var workspaceFamilies = {
    workspace: ['Switch to workspace', 'Go to the workspace matching the number.'],
    movetoworkspace: ['Move window to workspace', 'Move the focused window and follow it to the destination.'],
    movetoworkspacesilent: ['Send window to workspace', 'Move the focused window without switching workspaces.']
};
var directionFamilies = {
    movefocus: ['Focus a window', 'Move focus in the chosen direction.'],
    swapwindow: ['Swap windows', 'Swap the focused window with its neighbor.'],
    movewindow: ['Move a window', 'Move the focused window in the chosen direction.'],
    resizeactive: ['Resize a window', 'Resize the focused window along the indicated edge.']
};
var directions = {l:['Left',0],r:['Right',1],u:['Up',2],d:['Down',3]};
var windowsActions = {
    'snap-left':['snap','Snap a window','Place the active window along an edge of the screen.','Left',0],
    'snap-right':['snap','Snap a window','Place the active window along an edge of the screen.','Right',1],
    'snap-top':['snap','Snap a window','Place the active window along an edge of the screen.','Top',2],
    'snap-bottom':['snap','Snap a window','Place the active window along an edge of the screen.','Bottom',3],
    'monitor-left':['monitor','Move window to another monitor','Move the active window to the neighboring display.','Left',0],
    'monitor-right':['monitor','Move window to another monitor','Move the active window to the neighboring display.','Right',1],
    'desktop-left':['desktop','Switch virtual desktops','Switch to the neighboring virtual desktop.','Left',0],
    'desktop-right':['desktop','Switch virtual desktops','Switch to the neighboring virtual desktop.','Right',1]
};

function identify(row) {
    const id = row.id.substring(row.id.indexOf(':') + 1);
    const slash = id.indexOf('/');
    const action = slash < 0 ? id : id.substring(0,slash);
    const scope = slash < 0 ? '' : id.substring(slash);
    const match = /^dispatch:(workspace|movetoworkspace|movetoworkspacesilent) ([1-9]\d{0,3})$/.exec(action);
    if (match) return {name:match[1], copy:workspaceFamilies[match[1]], label:'Workspace ' + match[2], order:Number(match[2]), numeric:true, scope};
    const direction = /^dispatch:(movefocus|swapwindow|movewindow) ([lrud])$/.exec(action);
    if (direction) return {name:direction[1], copy:directionFamilies[direction[1]], label:directions[direction[2]][0], order:directions[direction[2]][1], scope};
    const resize = /^dispatch:resizeactive (-?\d{1,4}) (-?\d{1,4})$/.exec(action);
    if (resize) {
        const x = Number(resize[1]), y = Number(resize[2]);
        if ((x === 0) !== (y === 0)) {
            const d = directions[x ? (x < 0 ? 'l' : 'r') : (y < 0 ? 'u' : 'd')];
            return {name:'resizeactive', copy:directionFamilies.resizeactive, label:d[0] + ' · ' + Math.abs(x || y) + ' px', order:d[1], scope};
        }
    }
    if (row.source === 'caelestia' && (action === 'global:caelestia:switcher' || action === 'global:caelestia:switcherBack')) {
        const back = action.endsWith('Back');
        return {name:'switcher', copy:['Window switcher','Cycle through open windows.'], label:back ? 'Backward' : 'Forward', order:back ? 1 : 0, scope};
    }
    if (row.source === 'caelestia' && !scope.replace('/release','') && (action === 'global:caelestia:launcher' || action === 'ipc:drawers.toggle:launcher')) {
        return {name:'launcher', copy:['App launcher','Open or close the app launcher.'], label:scope ? 'On release' : 'On press', order:scope ? 0 : 1, scope:''};
    }
    if (row.id.indexOf('windows:') === 0 && Object.prototype.hasOwnProperty.call(windowsActions, action)) {
        const entry = windowsActions[action];
        return {name:entry[0], copy:[entry[1],entry[2]], label:entry[3], order:entry[4], scope};
    }
    return null;
}

function formatKeys(keys) {
    return keys.join('  /  ').replace(/\bSuper\b/g,'Win').replace(/\+/g,' + ');
}

function scopedDetail(scope) {
    return [/\/configured$/.test(scope) ? 'From Hyprland config.' : '',
        /\/unavailable$/.test(scope) ? 'Shortcut unavailable.' : '',
        /\/submap-/.test(scope) ? 'Only in its configured submap.' : '',
        /\/release(?:\/|$)/.test(scope) ? 'Triggers on key release.' : ''].filter(Boolean).join(' ');
}

// A shorthand range is only truthful if every number is present, maps to its own
// digit, and carries exactly the same set of modifier prefixes as every other row.
function digitRange(items) {
    const first = items[0].spec.order;
    const last = items[items.length-1].spec.order;
    if (first < 1 || last > 9 || last-first+1 !== items.length) return '';
    let prefixes = null;
    for (let i=0; i<items.length; ++i) {
        const {spec,row} = items[i];
        if (spec.order !== first+i) return '';
        const suffix = '+' + spec.order;
        if (!row.keys.every(key => key.endsWith(suffix))) return '';
        const current = row.keys.map(key => key.slice(0,-suffix.length)).sort();
        if (prefixes && JSON.stringify(prefixes) !== JSON.stringify(current)) return '';
        prefixes = current;
    }
    return formatKeys(prefixes.map(prefix => prefix + '+' + first + '–' + last));
}

function collapse(rows) {
    const ordered = [];
    const families = Object.create(null);
    for (const row of rows) {
        const spec = identify(row);
        if (!spec) { ordered.push(row); continue; }
        const source = row.source || 'windows';
        const id = source + ':family:' + spec.name + spec.scope;
        if (!families[id]) {
            families[id] = {id, source, items:[]};
            ordered.push(families[id]);
        }
        families[id].items.push({spec,row});
    }
    return ordered.map(group => {
        if (!group.items) return group;
        if (group.items.length === 1) return group.items[0].row;
        const items = group.items.sort((a,b) => a.spec.order-b.spec.order);
        const members = items.map(item => item.row);
        const spec = items[0].spec;
        const range = spec.numeric ? digitRange(items) : '';
        const labels = items.map(item => item.spec.label + ': ' + formatKeys(item.row.keys));
        return {id:group.id, source:group.source, group:members[0].group, title:spec.copy[0],
            detail:[group.source === 'windows' ? 'Windows default:' : '', scopedDetail(spec.scope),
                spec.numeric && !range ? 'Use the listed shortcut for each destination.' : spec.copy[1]].filter(Boolean).join(' '),
            keys:members.reduce((all,row) => all.concat(row.keys),[]),
            wmKeys:members.reduce((all,row) => all.concat(row.wmKeys || []),[]),
            keyDisplay:range || labels.join('\n'),
            tags:[], members};
    });
}

if (typeof module !== 'undefined') module.exports = {collapse, formatKeys};
