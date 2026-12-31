# Aether user mods

- [Start Aether and AetherWM at Windows sign-in](#start-aether-and-aetherwm-at-windows-sign-in)
- [Forest Mist dark palette](#forest-mist-dark-palette)
- [Solar shell colours](themes/solar/README.md)
- [Teahouse and Spiral Stair desktop art](teahouse-desktop/README.md)
- [HYTE Y70 clock and demo widgets](#hyte-y70-clock-and-demo-widgets)
- [Windows shortcut guide](shortcut-guide-families/README.md)
- [Y70 edge-gesture settings and rollback](edge-input/README.md)
- [Show desktop](#show-desktop)
- [Pointer focus](#pointer-focus)
- [Workspace layouts by display](#workspace-layouts-by-display)
- [Windows screenshot and launcher routes](windows-workflows.md)

## Start Aether and AetherWM at Windows sign-in

Install Aether Shell and [build AetherWM from the fork](../docs/rebuild.md#standalone-aetherwm-build-step-2) first. The fork keeps hidden Windows tab proxies out of the layout without a startup rule. Point the shell at the new `bin` directory and keep **Run as administrator** off. The packaged `Caelestia.exe` starts the shell; the shell reads its saved settings and starts AetherWM with the configured WM mode and bindings. Do not also register a separate AetherWM startup entry.

From the Windots root, in PowerShell under the Windows account that uses Aether:

```powershell
.\aether\Set-SignInStartup.ps1 -Mode Check
.\aether\Set-SignInStartup.ps1 -Mode Enable
```

The script restores the same `HKCU` `Caelestia` Run entry used by Aether Setup. It defaults to the per-user install and accepts `-AetherExe` for another package location. It does not download programs or overwrite the shell, WM, or their settings. If Windows has disabled the entry, re-enable it in **Settings → Apps → Startup**. Use `-Mode Disable` to remove a matching entry; neither enable nor disable stops running processes.

Verify at the next Windows **sign-in**, not just after manually opening Aether: both `qsw.exe` and `aetherwm.exe` should be running in your desktop session. In Task Manager, use **Open file location** on `aetherwm.exe` to confirm it came from the selected `bin` directory. If the entry is enabled but the shell does not stay up, check `%LOCALAPPDATA%\AetherShell\launcher.log`. If the shell starts but the WM does not, recheck the saved AetherWM path and the shell log. This setup does not install experimental hotkey helpers, change Explorer, or register a system boot service.

For an earlier launch, [move this entry to the optional Windots sign-in task](../startup/README.md). Use one launch route, not both.

## Forest Mist dark palette

Forest Mist uses dark canopy greens for surfaces, muted jade for active controls, olive for secondary accents, and warm mist gold for tertiary accents. It uses Aether's native `scheme.json` reader, not a QML override. The palette does not include or change any wallpaper. It does not change Windows system colors or other apps' themes.

From the Windots root in PowerShell, under the Windows account that runs Aether:

```powershell
.\aether\themes\Apply-ForestMist.ps1
.\aether\themes\Apply-ForestMist.ps1 -Mode Apply
```

The first command checks the installed palette without writing. The second makes Forest Mist the active dark palette and preserves a backup if a different scheme exists. Aether's watcher normally updates the running shell without restarting it. The state location is `$env:XDG_STATE_HOME\caelestia\scheme.json` when that variable is set, otherwise `%USERPROFILE%\.local\state\caelestia\scheme.json`. Set `-StateRoot` explicitly if the running shell uses a different state root. Other scheme selectors can overwrite this file.

To undo, first confirm the active file still matches Forest Mist with the check command. Restore the backup path printed by the installer or, if no scheme existed before, remove only `scheme.json` and restart Aether to return to its built-in colors. Do not overwrite a theme selected after Forest Mist.

## Show desktop

`Win+D` reveals the Aether desktop across all monitors. Press it again without leaving the empty view to restore each monitor's original workspace. Switching workspaces, activating another app, or opening a window on any monitor drops that return. The next press starts a fresh reveal from the workspaces now on screen. Monitors that are already empty stay put.

This binding requires the all-monitor AetherWM implementation of `toggledesktop`. The earlier dispatcher with the same name only reveals the focused monitor. For the Windows AetherWM `hyprland.conf` setup, copy `windots-desktop-reveal.conf` beside the active `hyprland.conf` (normally `%USERPROFILE%\.config\hypr\`) and add this line at top level:

```ini
source = windots-desktop-reveal.conf
```

Remove any other `SUPER, D` binding before loading it. Run `hyprctl reload` and check `hyprctl -j binds` for one `D` binding with dispatcher `toggledesktop`. To undo, remove the `source` line and reload. Keep this fragment out of Linux Hyprland and do not load it from an older AetherWM build.

## Workspace layouts by display

With an AetherWM build supporting `aether.display_layout`, use `aetherwmc monitor-information` to identify each panel. To reproduce the desktop layout, use `scrolling` for the main and pen displays, `rows` for the ultrawide, and leave the case display unlisted so it inherits its usual layout. Store the real identifiers **locally**, not in this repository. For example, put this in `aetherwm-display-layout.local.conf` beside `hyprland.conf`, replacing the example identifiers before use:

```ini
aether {
    display_layout {
        serial:EXAMPLE-MAIN = scrolling
        serial:EXAMPLE-PEN = scrolling
        serial:EXAMPLE-ULTRAWIDE = rows
    }
}
```

Add `source = aetherwm-display-layout.local.conf` once to `hyprland.conf`. If a serial is absent or shared, use `device:` followed by the full device instance ID instead. Reload with `aetherwm reload`, check the server reply, and verify the layouts on the intended displays. To undo, remove the include and reload. This sets inherited layout, not which apps open on each monitor.

## Pointer focus

The [pointer focus fragment](windots-pointer-focus.conf) enables Windows hover activation and
disables AetherWM's cursor warping when focus changes. Hover activation is a Windows setting,
not a filter limited to Aether-managed windows. The two controls are independent.

For the Windows AetherWM Hyprland configuration, copy `windots-pointer-focus.conf` beside the
active `hyprland.conf`. Add these lines at top level, replacing the sample path with the full
path to the `aetherwmc.exe` beside your installed `aetherwm.exe`. Leave the assignment unquoted;
the fragment quotes the executable when it runs.

```ini
$windotsPointerFocusCli = C:\Tools\AetherWM\bin\aetherwmc.exe
source = windots-pointer-focus.conf
```

The `exec-once` actions run at WM startup, not on `hyprctl reload`. To apply right away, run
`aetherwmc.exe mouse-follows-focus disable` and
`aetherwmc.exe focus-follows-mouse enable --implementation windows` using the installed CLI.
In `aetherwmc.exe state`, check that `focus_follows_mouse` is `"Windows"` and
`mouse_follows_focus` is `false`.

To return to click-to-focus with cursor warping, remove both lines from the parent config
and run `aetherwmc.exe focus-follows-mouse disable --implementation windows` and
`aetherwmc.exe mouse-follows-focus enable`. Do not use the fragment with Linux Hyprland.

## HYTE Y70 clock and demo widgets

`Y70Widgets.qml` is the combined clock, dashboard and agenda for the Windows Aether / Caelestia shell. It renders only when exactly one display reports a HYTE Y70 model. It reserves no desktop space and takes no keyboard focus. The clock shows a short date, stacked 24-hour digits, and current conditions in Celsius from Aether's existing weather service. Weather is optional; the mod does not supply a location or its own weather provider.

In dedicated mode (one eligible fullscreen Corner Lamp window on the Y70), swipe right from the clock to the transparent demo dashboard and left to return. Both pages move with the gesture over stationary artwork. Release past halfway to switch; at or below halfway, the current page stays. Swipe down to open Agenda from either page. The dashboard toggles only in-memory demo lights, and Agenda uses sample events: neither connects to a device, calendar or Home Assistant server.

In dedicated mode the overlay owns pointer input on the Y70; it does not pass contacts to the lamp. Without one eligible fullscreen lamp, the clock stays visible, solid-colored and click-through. Inversion samples only the eligible lamp window, never the desktop. If its frame is unavailable or mismatched, the clock uses its solid apricot color. To always use solid ink, set `invertLamp` to `false` in the installed copy. Inversion can have low contrast over mid-gray. This mod does not configure the lamp or any lighting feed.

### Install or roll back

In the signed-in Aether user's `%USERPROFILE%\.config\caelestia\user\mods`, install only `Y70Widgets.qml`. On an existing install, first stop Aether and back up the current `Y70Widgets.qml` and standalone `Y70Clock.qml` outside the `mods` directory. Remove the standalone clock from the active mod set before adding the combined mod; running both paints two clocks. Leave unrelated mods and settings unchanged. For a fresh install, create the `mods` directory if needed.

Start Aether and check `qs ipc call user mods` and `qs ipc call y70widgets status`. With multiple shell instances, use `qs ipc --pid <PID> call …` for the Aether instance. A running shell can rediscover mods with `qs ipc call user rescan`. To roll back, stop Aether, remove the combined file and restore only the saved files from this migration, then start Aether again. Do not copy `test_page_motion.py` into `mods`.

### Test the page gestures

With Python and PySide6 installed, run from the repository root:

```sh
env -u Y70_FRAME_DIR QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software python aether/test_page_motion.py
```

This runs the production page components with injected Qt touch events and a fixture clock and backdrop. It checks the release threshold in both directions, the shared page offset, unchanged backdrop pixels, swipe-versus-tap isolation, and Agenda on both pages. It does not exercise the Windows shell, artwork capture or physical touch routing.
