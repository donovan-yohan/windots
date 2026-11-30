# Aether user mods

- [HYTE Y70 clock and demo widgets](#hyte-y70-clock-and-demo-widgets)
- [Windows shortcut guide](shortcut-guide-families/README.md)
- [Y70 edge-gesture settings and rollback](edge-input/README.md)
- [Show desktop](#show-desktop)

## Show desktop

`Win+D` reveals the Aether desktop across all monitors. Press it again without leaving the empty view to restore each monitor's original workspace. Switching workspaces, activating another app, or opening a window on any monitor drops that return. The next press starts a fresh reveal from the workspaces now on screen. Monitors that are already empty stay put.

This binding requires the all-monitor AetherWM implementation of `toggledesktop`. The earlier dispatcher with the same name only reveals the focused monitor. For the Windows AetherWM `hyprland.conf` setup, copy `windots-desktop-reveal.conf` beside the active `hyprland.conf` (normally `%USERPROFILE%\.config\hypr\`) and add this line at top level:

```ini
source = windots-desktop-reveal.conf
```

Remove any other `SUPER, D` binding before loading it. Run `hyprctl reload` and check `hyprctl -j binds` for one `D` binding with dispatcher `toggledesktop`. To undo, remove the `source` line and reload. Keep this fragment out of Linux Hyprland and do not load it from an older AetherWM build.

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
