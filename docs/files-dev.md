# Set up Files Dev with Aether

Use the [Files fork's main branch](https://github.com/donovan-yohan/Files/tree/main) with the `FilesDev` package and `files-dev.exe` alias. The browsing fixes, native launcher packaging and opt-in Caelestia theme are included in the [source used for FilesDev 4.3.4.11](https://github.com/donovan-yohan/Files/commit/a607eec9142ea79a6508762a3b12d5adbdf801bc). The setup script configures an existing installation; it does not install that package.

1. Close Files Dev.
2. From the windots checkout, run this command in PowerShell 7.

   ```powershell
   .\files\Apply-Setup.ps1
   ```

3. If AetherWM is running, reload its Hyprland configuration or restart AetherWM. Aether Shell reloads its own keybinds when the file changes.
4. Press **Win+E** to open Files Dev. Check the sidebar and font. Open **Open Windots Project in Files** from Start to verify the project shortcut.

The script merges [the appearance settings](../files/appearance.json) into Files Dev and uses the copy of Google Sans Flex bundled with Aether. It routes the Aether Shell shortcut through `files-dev:`. AetherWM has a separate shortcut and can intercept Win+E when it runs. The script updates `$fileManager` when the AetherWM config uses the standard `$mainMod, E, exec, $fileManager` binding. For a custom binding, set its command to `explorer.exe files-dev:`.

Before replacing an existing file, the script puts a copy under `%LOCALAPPDATA%\windots\backups`. Close Files Dev and restore those copies to undo the setup. Reload AetherWM after restoring its configuration.

## Edit the Caelestia theme

For an already configured installation, exit Files Dev fully, run `.\Set-AppPalette.ps1 -App Files` in PowerShell 7.5 or newer, and reopen with Win+E. Add `-WhatIf` for a preview, even while Files is running. This colors the file area, sidebar, toolbar, menus and interaction states without reinstalling fonts, changing shortcuts or replacing your tab layout. It backs up each changed settings file beside the original. Restore those backups with Files closed to undo, or merge only the color keys back if you have made later edits.

The two presets, [appearance.json](../files/appearance.json) and [caelestia-style.json](../files/caelestia-style.json), use colors from [Aether Forest Mist](../aether/themes/forest-mist-dark.json). This is a saved theme, not a running watcher. When revising the palette, run `python -m unittest test_app_palette` from the repository root to check both native presets against the shell roles.

| Field | Controls |
| --- | --- |
| `cornerRadius`, `panelRadius` | Controls, tab chrome, menus, and the floating sidebar, in device-independent pixels |
| `padding` | Icon spacing in tabs and inset around context-menu content |
| `surfaceInset` | Gap above the floating sidebar and the file toolbar |
| `accent`, `onAccent`, `selected`, `hover`, `pressed` | Accent, selected and hovered surfaces, and pressed states |
| `panel`, `outline` | Context-menu background and border |
| `motionMilliseconds`, `overshoot`, `overshootAt` | Duration, amount, and peak position of the animation for context menus and tab switches. Set duration to `0` for no theme motion. |
| `iconPack` | `MaterialRounded` for sidebar navigation, pinned folders, and common locations or `Windows` for the Files defaults |

The current preset uses Aether's medium control radius and padding, its small surface spacing, and the active bar radius. The animation uses the 350 ms expressive-fast duration and approximates the curve with its peak position and amount. These values are a one-time copy.

The Material Rounded option uses Aether's bundled Material Symbols Rounded font when available. To use a copy at another location, pass its font file with `-MaterialRoundedFont`. Windows supplies the folder and file-type icons in the file list. Remove `caelestia-style.json` from the Files Dev `LocalState\settings` folder and reopen the app to disable the theme extensions.
