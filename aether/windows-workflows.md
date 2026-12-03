# Windows screenshot and launcher routes

Check these with Aether started manually before enabling sign-in startup. Keep your existing Hyprland includes and Caelestia keybind overrides; Windots does not install a replacement profile.

## Windows Snipping Tool

Leave **Win+Shift+S** to Windows. Do not add a Caelestia screenshot command on this chord or route it through AetherWM. The fork's [starter and generated Hyprland defaults](https://github.com/donovan-yohan/Aether/pull/3) put the optional “send to magic workspace” binding on **Alt+Shift+S** instead. The fork leaves both the [dedicated capture host](https://github.com/donovan-yohan/Aether/pull/5) and the [newer Snipping Tool overlay](https://github.com/donovan-yohan/Aether/pull/17) unmanaged without exempting the editor. Older effective user config does not automatically adopt template changes.

If your existing Hyprland config still uses `bind = $mainMod SHIFT, S, movetoworkspace, special:magic` with Super (or Alt acting like Super), back up the file that owns the binding. Remove that row; if you want to keep the move action and **Alt+Shift+S** is free, replace only the row with:

```ini
bind = ALT SHIFT, S, movetoworkspace, special:magic
```

Leave the plain `$mainMod, S` toggle alone. Remove only a conflicting screenshot-chord override in the Caelestia keybind editor; leave other overrides and the default inheritance intact. After reload, `hyprctl -j binds` should have no Win+Shift+S action. Press the physical chord, make a small region capture, and check the clipboard; then press the chord again and cancel. Neither gesture should move the active window, show the launcher's UI, or leave the capture overlay tiled. To undo the edit, restore the saved row or file and reload; do not overwrite later user edits.

## Win launcher and launch origin

Use Caelestia and keep its inherited **Super** release binding for `caelestia:launcher` instead of adding a second local hotkey. Under **Aether Settings → Panels → Launcher → Opening apps**, choose **Open here** for **Closed app** and **Running multi-window app**, and **Go to existing** for **Running single-instance app**. The fork's [Open here contract](https://github.com/donovan-yohan/Aether/blob/dcb0c3586c36204edff9e9fd711de8baa623f1f8/tests/launcher-workspace/OPEN.md) distinguishes ordinary **Open**, which leaves placement to Windows or the app, from **Open here**. Keep the per-app temporary-workspace selections separate: an opted-in app can still take that route on ordinary activation.

An existing install may still load a per-user shell whose launcher selects the focused display, even after the binaries were updated. Verify the running shell's entrypoint and its launcher sources. If those files are older than the qualified release, reconcile just the affected files against a backup of the effective shell. Do not reset or replace the entire user configuration to get the new launcher route. Choosing the screen under the pointer for a bare Win tap is a launcher behavior, not Windows hover-to-focus or cursor warping. Keep those pointer preferences unchanged.

With two displays, leave a focused app on one, move the pointer to an empty workspace on the other, and tap Win. The launcher must appear on the hovered display and take typing there. For each dashboard or launcher entrypoint you use, open a supported multi-window app on the originating display/workspace and check that the existing window on the other display stays put. Repeat while the pointer is over the other display after opening the launching surface, to distinguish the surface's origin from the most recent pointer location. Test **Escape** and a modified Win chord as controls. These are acceptance checks, not a claim that all fork builds pass all of them. Use the shell, Config plugin, and WM from the same qualified release; a preference or keybind alone cannot fix placement.

### Restore just the launcher settings

Use Aether's settings UI to change only the choices above. In the launcher provider selector, choose **Caelestia**. In **Opening apps**, **Reset opening defaults** restores the three action choices without changing the per-app temporary-workspace list. If the choices already match, leave them alone. To undo a preference change, restore just its prior choice in the same UI; do not overwrite a full settings file or apply a whole appearance preset.

For readback, the corresponding fields are `mixLauncher: "caelestia"` in the effective `windows.json` and `launcher.closedAction: "here"`, `launcher.multiWindowAction: "here"`, and `launcher.singleInstanceAction: "visit"` in `shell.json`. On a matching build an omitted field can inherit the correct default; verify the effective UI rather than requiring an explicit override.

## No-console Open Floating

The optional [Win+Shift+O fragment](windots-open-floating.conf) uses AetherWM's no-argument `openfloating` dispatcher in Windows Hyprland mode. It needs a matched AetherWM/client build with the native chooser. A client that only accepts `open-floating <EXECUTABLE>` is too old. Check the adjacent `aetherwmc.exe open-floating --help` for `--choose` before loading the fragment; that confirms the client option, not the WM or desktop path. Use a qualified matched pair, not a console CLI shortcut, an `exec` wrapper, or a global floating rule.

Check **both** the WM's effective `hyprctl -j binds` and the running shell's native shortcuts (for example, the Caelestia/Aether inventory in Windots Shortcut Guide) for Win+Shift+O. Include inherited/overridden shortcuts and WM submaps; do not remove a personal binding to make room. If a conflict cannot be resolved with an unused chord, leave the fragment unloaded. Keep Win+Shift+S free for Windows, and keep the plain Win release binding unchanged.

Copy `windots-open-floating.conf` beside the active `hyprland.conf` without replacing an existing file. Back up the parent outside the active include paths, then add this line once at top level with no active submap:

```ini
source = windots-open-floating.conf
```

After `hyprctl reload`, require exactly one matching global `openfloating` row with an empty argument. Press the chord: confirm that the chooser opens without a console, cancel once without starting an app, then choose a local test executable and watch its first window float. Open the same test executable normally and check that its normal placement still applies. To undo, remove only the owned `source` line, reload and verify that `openfloating` is no longer bound. Remove the copied fragment only if it still matches the Windots file. Leave subsequent personal edits alone.
