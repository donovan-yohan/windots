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

Use Caelestia and keep its inherited **Super** release binding for `caelestia:launcher` instead of adding a second local hotkey. Under **Aether Settings → Panels → Launcher → Opening apps**, choose **Open here** for **Closed app** and **Running multi-window app**, and **Go to existing** for **Running single-instance app**. The fork's [Open here contract](https://github.com/donovan-yohan/Aether/blob/b9dd39c0d135451fe32c3cda11ef321c264354a9/tests/launcher-workspace/OPEN.md) distinguishes ordinary **Open**, which leaves placement to Windows or the app, from **Open here**. For a supported closed or multi-window app, **Open here** can confirm a new tile when the target policy creates a standalone tile. If the target would append the window to a stack, the launch follows ordinary placement on its actual display and **Open here** is unconfirmed. Keep the per-app temporary-workspace selections separate: an opted-in app can still take that route on ordinary activation.

An existing install may still load a per-user shell whose launcher selects the focused display, even after the binaries were updated. Verify the running shell's entrypoint and its launcher sources. If those files are older than the qualified release, reconcile just the affected files against a backup of the effective shell. Do not reset or replace the entire user configuration to get the new launcher route. Choosing the screen under the pointer for a bare Win tap is a launcher behavior, not Windows hover-to-focus or cursor warping. Keep those pointer preferences unchanged.

With two displays, leave a focused app on one, move the pointer to an empty workspace on the other, and tap Win. The launcher must appear on the hovered display and take typing there. In the Caelestia launcher, use **Open here** on a supported multi-window app with a standalone-tile target. Check that the new window opens on the launcher's display and workspace, while the existing one stays put. Repeat with the pointer over the other display after the launcher opens to distinguish its origin from the latest pointer location. Test **Escape** and a modified Win chord as controls. These checks do not cover separate dashboard or other launcher routes. Use the shell, Config plugin, and WM from the same qualified release; a preference or keybind alone cannot fix placement.

### Restore just the launcher settings

Use Aether's settings UI to change only the choices above. In the launcher provider selector, choose **Caelestia**. In **Opening apps**, **Reset opening defaults** restores the three action choices without changing the per-app temporary-workspace list. If the choices already match, leave them alone. To undo a preference change, restore just its prior choice in the same UI; do not overwrite a full settings file or apply a whole appearance preset.

For readback, the corresponding fields are `mixLauncher: "caelestia"` in the effective `windows.json` and `launcher.closedAction: "here"`, `launcher.multiWindowAction: "here"`, and `launcher.singleInstanceAction: "visit"` in `shell.json`. On a matching build an omitted field can inherit the correct default; verify the effective UI rather than requiring an explicit override.

## No-console Open Floating

The optional [Win+Shift+O fragment](windots-open-floating.conf) uses the fork's [native Open Floating chooser](https://github.com/donovan-yohan/Aether/blob/b9dd39c0d135451fe32c3cda11ef321c264354a9/aetherwm/README.md#open-floating) in Windows Hyprland mode. In that source, the [no-argument WM dispatcher](https://github.com/donovan-yohan/Aether/blob/b9dd39c0d135451fe32c3cda11ef321c264354a9/aetherwm/komorebi/src/hypr/binds.rs#L567-L572) starts the [adjacent chooser client without a console](https://github.com/donovan-yohan/Aether/blob/b9dd39c0d135451fe32c3cda11ef321c264354a9/aetherwm/komorebi/src/hypr/open_floating.rs#L57-L92).

Use `aetherwm.exe` and the adjacent `aetherwmc.exe` from the same qualified build. This source pin does not qualify installed binaries. Before loading the fragment, check `aetherwmc.exe open-floating --help` on that adjacent client for `--choose`. If help only accepts `open-floating <EXECUTABLE>`, leave the fragment unloaded. The help check confirms the client option, not the WM or desktop path. Do not substitute a console CLI shortcut, an `exec` wrapper, or a global floating rule.

Check **both** the WM's current `hyprctl -j binds` output and the running shell's native shortcuts (for example, the Caelestia/Aether inventory in [Windots Shortcut Guide](shortcut-guide-families/README.md#install-and-open)) for Win+Shift+O. If **Alt works like Super** (`--hyprland-alt`) is enabled, also check Alt+Shift+O in both inventories: the WM can add that alias even if the shell already uses it. Include inherited/overridden shortcuts and WM submaps; leave the fragment unloaded if either required chord is occupied. Do not remove a personal binding to make room. Keep Win+Shift+S free for Windows, and keep the plain Win release binding unchanged.

Copy `windots-open-floating.conf` beside the active `hyprland.conf` without replacing an existing file. Back up the parent outside the active include paths, then add this line once at top level with no active submap:

```ini
source = windots-open-floating.conf
```

After `hyprctl reload`, require exactly one matching global Win+Shift+O `openfloating` row with an empty argument before pressing the chord. Confirm that the chooser opens without a console, then cancel once without starting an app. Reopen it and choose a local test executable that starts a new process and opens an eligible window without a conflicting placement rule. Check that its first window floats. Close the test app, open it normally, and check that normal placement still applies. To undo, remove only the owned `source` line, reload, and verify that the matching row is gone. Remove the copied fragment only if it still matches the Windots file. Leave subsequent personal edits alone.
