# Solar shell colours

This opt-in Windots overlay makes the Aether shell follow the Teahouse’s lighting phase. It changes the full inherited shell palette, not the fixed per-monitor/workspace accents. A workspace still or accent picked in `workspace-appearance.json` keeps its existing precedence. The overlay does not write that file, `scheme.json`, Windows themes, Terminal or Files settings, or Corner Lamp preferences.

| Phase | Palette | Surface | Primary |
| --- | --- | --- | --- |
| Sunrise | Lilac Sunrise | `#1e1728` | `#d7bcff` |
| Day | Forest Mist (unchanged) | `#131c16` | `#97cdb5` |
| Sunset | Ember Sunset | `#251813` | `#ffb787` |
| Night | Ink Night | `#121a29` | `#b6ccff` |

## Timing

The Teahouse and shell read one phase from `TeahouseSkyClock`. With valid coordinates in `%LOCALAPPDATA%\Corner Lamp\solar-location.txt`, the clock uses the same offline sunrise, sunset and fade bounds as [Corner Lamp `001d680`](https://github.com/donovan-yohan/corner-lamp/blob/001d680385e37e8a4a269035c2e46bdb2e8f6d75/src/solar.rs). The lamp still crossfades continuously; the two desktop looks select the dominant lamp phase at the midpoint of each fade, on the Teahouse’s existing 10-second clock. The art still uses its own image fade. Enable **Follow the sun** in Corner Lamp and use its saved location rather than a launch-only override. Windots does not read the physical lamp output or follow manual/pause/preview states in Corner Lamp.

If the location is absent or invalid, the shell still follows the Teahouse: the existing same-day weather sunrise/sunset, then the original local-hour fallback. No new weather source or location file is needed. Coordinates are read locally and not published in status output.

## Install and undo

Use Python 3.12+ and the effective Aether shell tree containing `services` and `modules`. Requires the [WorkspaceAppearance Aether revision](https://github.com/donovan-yohan/Aether/pull/12) and the [WorkspaceAppearance Teahouse restore](../../teahouse-desktop/README.md). The overlay checks the exact compatible QML and refuses unidentified or locally edited variants; it is not a general patch for all Aether releases.

With Aether closed and no other tool updating its source, from the Windots root:

```powershell
$shell = Join-Path $HOME '.config\quickshell\aether'
python .\aether\themes\solar\install.py --shell $shell
python .\aether\themes\solar\install.py --shell $shell --mode apply
```

If the background entry is locally customized, review the Teahouse loader and its display routing before passing `--reviewed-background <raw-sha256>` to both check and apply. The installer still pins the clock and art consumer and never rewrites the background entry.

Start Aether the normal way. In Aether Settings choose **Aether colours → My scheme** if you want Aether’s own bar and panels to use the live palette instead of a fixed skin. Existing skin overrides still win for the roles they specify. `qs ipc call teahouseSky status` reports the phase (`0` sunrise, `1` day, `2` sunset, `3` night) and timing source. `qs ipc call windotsSolarTheme status` reports the live surface and primary palette colours. `qs ipc call teahouseSky preview 2` previews the sunset plate and shell palette for 30 seconds without changing the lamp; `preview -1` ends the preview. Use the intended shell PID if multiple instances are running.

To remove it, close Aether and run the same installer with `--mode undo`. That restores the exact previous QML contents and removes only the two matching overlay assets. Undo before rerunning the Teahouse restore or updating Aether; if the owner files have changed, reconcile them manually rather than overwriting the new version. Removing the overlay leaves the original manual scheme and workspace profiles untouched.

## Checks

- `node --test aether/themes/solar/schedule.test.cjs` checks seasonal timing, fade midpoints, UTC rollover, DST, invalid locations and opaque palette contrast.
- `python aether/themes/solar/test_solar.py <stock-Colours.qml> <stock-Background.qml>` runs the actual art restore and overlay installer against a disposable Aether tree, including dry run, reapply, conflict refusal and byte-exact undo. Take the two stock files from the same [compatible Aether revision](https://github.com/donovan-yohan/Aether/tree/0868a9211aeeaac02ea6223cb96a3a4a53649ae0/shell): `services/Colours.qml` and `modules/background/Background.qml`. Add `--qt` with PySide6 6.10.2 to exercise the real palette consumer and mounted Teahouse, driven by fixture inputs rather than a Windows lamp or weather service. The offscreen check does not render the 3D turntable.

The Aether QML overlay edits are under [AGPL-3.0](../../teahouse-desktop/LICENSE-AGPL-3.0).
