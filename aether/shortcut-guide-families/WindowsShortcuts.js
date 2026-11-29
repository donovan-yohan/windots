// Windows 11 defaults for the shortcut dictionary. No hook inspection or execution.
// Data provenance and the exact source chords are in windows-shortcut-sources.md.
var defaults = [
    // id, group, title, action, chords, search phrases
    ['show-desktop', 'Desktop', 'Show or hide desktop', 'Show or hide the desktop.', ['Super+D'], ['show desktop', 'hide windows']],
    ['switch-windows', 'Desktop', 'Switch open windows', 'Switch between open windows. Hold Alt and press Tab again to keep cycling.', ['Alt+Tab'], ['switch app', 'cycle windows']],
    ['window-menu', 'Desktop', 'Open active window menu', 'Open the context menu for the active window.', ['Alt+Space'], ['window context menu', 'system menu']],
    ['lock-pc', 'Desktop', 'Lock the PC', 'Lock the computer.', ['Super+L'], ['lock computer', 'lock screen']],
    ['task-manager', 'Desktop', 'Open Task Manager', 'Open Task Manager.', ['Ctrl+Shift+Esc'], ['process list', 'task manager']],
    ['quick-link', 'Desktop', 'Open Quick Link menu', 'Open the Quick Link menu, the same menu as right-clicking Start.', ['Super+X'], ['power user menu', 'start context menu']],
    ['search', 'Desktop', 'Open Windows Search', 'Open Windows Search.', ['Super+S'], ['find apps', 'system search']],
    ['notifications', 'Desktop', 'Open notifications and calendar', 'Open notification center and calendar.', ['Super+N'], ['notification center', 'calendar']],
    ['widgets', 'Desktop', 'Open Widgets', 'Open Widgets.', ['Super+W'], ['widget board']],
    ['settings', 'Desktop', 'Open Windows Settings', 'Open Settings.', ['Super+I'], ['system settings', 'preferences']],

    ['snap-layouts', 'Window layout', 'Open snap layouts', 'Open the snap layouts.', ['Super+Z'], ['tile windows', 'arrange windows']],
    ['snap-left', 'Window layout', 'Snap window left', 'Snap the window to the left side of the screen.', ['Super+Left'], ['tile left', 'left half']],
    ['snap-right', 'Window layout', 'Snap window right', 'Snap the window to the right side of the screen.', ['Super+Right'], ['tile right', 'right half']],
    ['snap-top', 'Window layout', 'Snap window to top half', 'Snap the active window to the top half of the screen.', ['Super+Alt+Up'], ['tile top', 'vertical split']],
    ['snap-bottom', 'Window layout', 'Snap window to bottom half', 'Snap the active window to the bottom half of the screen.', ['Super+Alt+Down'], ['tile bottom', 'vertical split']],
    ['monitor-left', 'Window layout', 'Move window to left monitor', 'Move the active window to the monitor on the left.', ['Super+Shift+Left'], ['move to other screen', 'move to left display']],
    ['monitor-right', 'Window layout', 'Move window to right monitor', 'Move the active window to the monitor on the right.', ['Super+Shift+Right'], ['move to other screen', 'move to right display']],

    ['task-view', 'Virtual desktops', 'Open Task View', 'Open Task View.', ['Super+Tab'], ['desktop overview', 'see virtual desktops']],
    ['new-desktop', 'Virtual desktops', 'Create virtual desktop', 'Create another virtual desktop.', ['Super+Ctrl+D'], ['add workspace', 'new desktop']],
    ['desktop-left', 'Virtual desktops', 'Switch to desktop on the left', 'Switch to a virtual desktop on the left.', ['Super+Ctrl+Left'], ['previous workspace', 'previous desktop']],
    ['desktop-right', 'Virtual desktops', 'Switch to desktop on the right', 'Switch to a virtual desktop on the right.', ['Super+Ctrl+Right'], ['next workspace', 'next desktop']],
    ['close-desktop', 'Virtual desktops', 'Close current virtual desktop', 'Close the virtual desktop you are using.', ['Super+Ctrl+F4'], ['close workspace', 'remove desktop']],

    ['file-explorer', 'File Explorer', 'Open File Explorer', 'Open File Explorer.', ['Super+E'], ['browse files', 'open explorer']],
    ['explorer-address', 'File Explorer', 'Focus the address bar', 'In File Explorer, focus the address bar.', ['Ctrl+L'], ['folder path', 'explorer address bar']],
    ['explorer-parent', 'File Explorer', 'Go to parent folder', 'In File Explorer, move up one level in the folder path.', ['Alt+Up'], ['up one folder', 'parent directory']],
    ['explorer-new-folder', 'File Explorer', 'Create a folder', 'In File Explorer, create a new folder.', ['Ctrl+Shift+N'], ['new folder', 'new directory']],
    ['explorer-new-tab', 'File Explorer', 'Open a new Explorer tab', 'In File Explorer, open a new tab and switch to it.', ['Ctrl+T'], ['new file tab']],
    ['explorer-close-tab', 'File Explorer', 'Close an Explorer tab', 'In File Explorer, close the active tab, or the window if only one tab is open.', ['Ctrl+W'], ['close file tab']],
    ['explorer-rename', 'File Explorer', 'Rename selected item', 'In File Explorer, rename the selected item.', ['F2'], ['rename file', 'rename folder']],

    ['region-screenshot', 'Screen capture', 'Capture a screen region', 'Select a screen region to copy a screenshot to the clipboard.', ['Super+Shift+S'], ['snip', 'partial screenshot']],
    ['window-screenshot', 'Screen capture', 'Capture active window', 'Copy a screenshot of the active window to the clipboard.', ['Alt+PrtScn'], ['window screenshot', 'print screen']],

    ['voice-dictation', 'Input', 'Open voice dictation', 'Open voice dictation.', ['Super+H'], ['voice typing', 'speech to text']],
    ['emoji', 'Input', 'Open emoji panel', 'Open the emoji panel.', ['Super+.', 'Super+;'], ['emoji picker', 'insert emoji']]
];

var modifierAliases = { win: 'super', windows: 'super', 'windows key': 'super', meta: 'super', control: 'ctrl' };
var modifierOrder = ['super', 'ctrl', 'alt', 'shift'];
var keyAliases = {
    escape: 'esc', return: 'enter', spacebar: 'space',
    'left arrow': 'left', arrowleft: 'left', 'right arrow': 'right', arrowright: 'right',
    'up arrow': 'up', arrowup: 'up', 'down arrow': 'down', arrowdown: 'down',
    'print screen': 'prtscn', printscreen: 'prtscn', prtsc: 'prtscn',
    period: '.', 'period (.)': '.', semicolon: ';', 'semicolon (;)': ';'
};

function own(obj, key) { return Object.prototype.hasOwnProperty.call(obj, key); }

function chordKey(value) {
    if (typeof value !== 'string') return '';
    var parts = value.toLowerCase().split('+').map(function(part) {
        return part.trim().replace(/\s+/g, ' ');
    });
    var key = parts.pop();
    if (!key) return '';
    var mods = parts.map(function(modifier) {
        return own(modifierAliases, modifier) ? modifierAliases[modifier] : modifier;
    });
    if (mods.some(function(mod) { return modifierOrder.indexOf(mod) < 0; })) return '';
    return modifierOrder.filter(function(mod) { return mods.indexOf(mod) >= 0; })
        .concat(own(keyAliases, key) ? keyAliases[key] : key).join('+');
}

// occupied is the flat list of chords claimed by other owners, not their actions or args.
// tags is an optional map of exact row IDs to trusted search phrases (string or string[]).
function rows(occupied, tags) {
    var claimed = Object.create(null);
    if (occupied && typeof occupied !== 'string') {
        for (var i = 0; i < occupied.length; i++) {
            var chord = chordKey(occupied[i]);
            if (chord) claimed[chord] = true;
        }
    }
    var result = [];
    defaults.forEach(function(entry) {
        var keys = entry[4].filter(function(key) { return !claimed[chordKey(key)]; });
        if (!keys.length) return;
        var id = 'windows:' + entry[0];
        var phrases = entry[5].slice();
        var local = tags && own(tags, id) ? tags[id] : null;
        if (typeof local === 'string') local = [local];
        if (local) {
            for (var j = 0; j < local.length; j++) {
                var phrase = typeof local[j] === 'string' ? local[j].trim() : '';
                if (phrase && phrases.indexOf(phrase) < 0) phrases.push(phrase);
            }
        }
        result.push({
            id: id, group: 'Windows · ' + entry[1], title: entry[2],
            detail: 'Windows default: ' + entry[3], keys: keys, tags: phrases
        });
    });
    return result;
}

// QML imports see the top-level rows function; Node consumers can require it.
if (typeof module !== 'undefined' && module.exports) module.exports = { rows: rows };
