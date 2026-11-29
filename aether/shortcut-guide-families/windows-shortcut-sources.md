# Windows 11 shortcut sources

The entries below are **Windows defaults**, not assertions that an individual shortcut currently reaches Windows. On 2026-11-29 the legacy Microsoft Support URL was fetched and redirected to [1]. The shortcut/action pairs were checked against its **Windows 11** tables, not the separate Windows 10 tables. Action excerpts omit links and normalize whitespace and the Windows-logo image.

`rows(occupied, tags)` accepts a flat list of claimed chords from the caller (shell and WM combined), and an optional trusted tag map keyed by the full `windows:<id>`. The module does not inspect hooks, execute actions, or read configuration. `Super` is the dictionary spelling of the Windows logo key. A claimed chord removes only that chord; an action disappears when no alternatives remain. The list omits opt-in or remappable defaults such as clipboard history, color filters, bare Print Screen and Copilot, plus hardware-specific, PowerToys and third-party shortcuts. File Explorer entries are explicitly scoped to File Explorer.

Table sections in [1]: **Key** = [Windows key](https://support.microsoft.com/en-us/accessibility/windows/keyboard-shortcuts-in-windows#windowskey), **General** = [Desktop and other general](https://support.microsoft.com/en-us/accessibility/windows/keyboard-shortcuts-in-windows#desktop), **Desktops** = [Multiple desktops](https://support.microsoft.com/en-us/accessibility/windows/keyboard-shortcuts-in-windows#multipledesktop), **Explorer** = [File Explorer](https://support.microsoft.com/en-us/accessibility/windows/keyboard-shortcuts-in-windows#fileexplorer).

| ID suffix | Section | Microsoft chord (alternates separated by `/`) | Microsoft action excerpt |
| --- | --- | --- | --- |
| `show-desktop` | Key | Windows key+D | Display and hide the desktop. |
| `switch-windows` | General | Alt+Tab | Switch between open windows. |
| `window-menu` | General | Alt+Spacebar | Open the context menu for the active window. |
| `lock-pc` | Key | Windows key+L | Lock the computer. |
| `task-manager` | General | Ctrl+Shift+Esc | Open Task Manager. |
| `quick-link` | Key | Windows key+X | Open the Quick Link menu. |
| `search` | Key | Windows key+S | Open search. |
| `notifications` | Key | Windows key+N | Open notification center and calendar. |
| `widgets` | Key | Windows key+W | Open Widgets. |
| `settings` | Key | Windows key+I | Open Settings. |
| `snap-layouts` | Key | Windows key+Z | Open the snap layouts. |
| `snap-left` | Key | Windows key+Left arrow | Snap the window to the left side of the screen. |
| `snap-right` | Key | Windows key+Right arrow | Snap the window to the right side of the screen. |
| `snap-top` | Key | Windows key+Alt+Up arrow | Snap the active window to the top half of the screen. |
| `snap-bottom` | Key | Windows key+Alt+Down arrow | Snap the active window to the bottom half of the screen. |
| `monitor-left` | Key | Windows key+Shift+Left arrow | Move the active window to the monitor on the left. |
| `monitor-right` | Key | Windows key+Shift+Right arrow | Move the active window to the monitor on the right. |
| `task-view` | Key | Windows key+Tab | Open Task View. |
| `new-desktop` | Desktops | Windows key+Ctrl+D | Create another desktop. |
| `desktop-left` | Desktops | Windows key+Ctrl+Left arrow | Switch between other desktops you've created on the left. |
| `desktop-right` | Desktops | Windows key+Ctrl+Right arrow | Switch between other desktops you've created on the right. |
| `close-desktop` | Desktops | Windows key+Ctrl+F4 | Close the desktop you're using. |
| `file-explorer` | Key | Windows key+E | Open File Explorer. |
| `explorer-address` | Explorer | Ctrl+L | Focus on the address bar. |
| `explorer-parent` | Explorer | Alt+Up arrow | Move up a level in the folder path. |
| `explorer-new-folder` | Explorer | Ctrl+Shift+N | Create a new folder. |
| `explorer-new-tab` | Explorer | Ctrl+T | Open a new tab and switch to it. |
| `explorer-close-tab` | Explorer | Ctrl+W | Closes the active tab. Closes the window if there's only one tab open. |
| `explorer-rename` | Explorer | F2 | Rename the selected item. |
| `region-screenshot` | Key | Windows key+Shift+S | Select a region of the screen to capture a screenshot to the clipboard. |
| `window-screenshot` | General | Alt+PrtScn | Capture a screenshot of the active window and copy it to the clipboard. |
| `voice-dictation` | Key | Windows key+H | Open voice dictation. |
| `emoji` | Key | Windows key+Period (.) / Windows key+Semicolon (;) | Open the emoji panel. |

Offline regression: `node --test test-windows-shortcuts.cjs` from this directory. This checks the data and caller-supplied ownership filtering, not QML wiring or Windows keystroke delivery.

## Sources

[1] [Keyboard shortcuts in Windows — Microsoft Support (Windows 11 tab)](https://support.microsoft.com/en-us/accessibility/windows/keyboard-shortcuts-in-windows#tabpanel_1_windows-11).
