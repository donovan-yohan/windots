# Teahouse desktop

- **XP-Pen Artist 24 Pro:** a warm desk backdrop and a live bamboo turntable. The desk is rendered once in Blender; the album label, record, arm, transport, fader, and amber display are drawn over it by Qt Quick 3D. Playback comes from Aether's existing Players service, volume from its current audio sink. No separate player or Godot app is needed.
- **Samsung LC34G55T:** the original Spiral Stair composition at 1440 × 3440, enabled only on a uniquely identified portrait display.

The other displays, the global wallpaper selection, Forest Mist palette, and user mods are not written by this package. The third-party global wallpaper is not mirrored here.

## Restore on Windows

Use Python 3.12 or later and Git for Windows. Use the Windows Aether build with its matching Qt Quick 3D QML module and DLLs available to the shell; the running installation was verified with Qt 6.11.2.0. Do not mix Qt versions or install this over a different `Background.qml` without reviewing the small routing patch. The starting file is [`shell/modules/background/Background.qml` at Aether revision `f6e9061`](https://github.com/donovan-yohan/Aether/blob/f6e9061a6b806dcd61454c0c326c75c4ff29c10d/shell/modules/background/Background.qml).

From the Windots root, with Aether closed and a backup of your configuration:

```powershell
$shell = Join-Path $HOME '.config\quickshell\aether'
python .\aether\teahouse-desktop\restore.py --shell $shell
python .\aether\teahouse-desktop\restore.py --shell $shell --apply
```

The first command is read-only. The second checks the pinned route and asset hashes before copying; it does not replace conflicting local files or reset global settings. The original installation's desk plate contains Blender metadata omitted from this archive. The archived plate keeps identical pixels; if the checker finds the original in a mounted slot, leave the working install alone. This is a restore package, not a migration between prototypes.

After starting Aether, run `qs ipc call teahouse status` and `qs ipc call samsungReadingRoom status`. `ready` should be true on each matching display, with the bamboo model and the 1440 × 3440 spiral artwork respectively. If multiple shell instances are present, use `qs ipc --pid <PID> call …`. The native validation used fixture transport for seek and play; it did not send test playback commands to a real app.

To undo a **fresh restore**, close Aether. Check that `Background.qml` still matches `mounted_background` in `manifest.json` and restore `Background.before-teahouse.qml.backup` in the same directory. The two asset folders can remain inert. Do not overwrite later edits or use that backup to undo a different installation.

## Editable art and runtime files

- `art/Tea-Hall-Bamboo-Belt-Drive.blend`: editable seated scene with packed textures. Its saved paths are relative. The separate seated render is a static fallback/reference; it is not the plate under the live deck.
- `art/Spiral-Stair-Generated-Original.png`: the generated source. `modules/background/samsung_spiral_stair/ForestHouseSpiralStair.png` is the exact portrait export installed on the Samsung.
- `modules/background/teahouse_bamboo_readout/`: QML, shaders, camera and pivot registrations, desk plate, compiled meshes, and Doto font. `art/obj/` holds the matching linear mesh sources. `art/convert_parts.py` converts them with PySide6 6.10.2 Balsam; stage `obj/` and the archived `Scene.js` in `runtime/` under a scratch output directory and run the script with that directory as its argument.
- `test/`: synthetic Qt fixtures. Copy them and the bamboo runtime into a scratch directory, then run `python preview.py --verify --capture verified` there with PySide6 6.10.2. This exercises Qt rendering and controls without Aether or real media accounts.

## Credits

The Aether routing patch modifies the Aether shell background on 2026-12-01 and is distributed under [AGPL-3.0](LICENSE-AGPL-3.0). Doto uses the [SIL Open Font License](modules/background/teahouse_bamboo_readout/Doto-OFL.txt). The Blender materials use Poly Haven's CC0 [bamboo veneer](https://polyhaven.com/a/bamboo_veneer), [black walnut veneer](https://polyhaven.com/a/black_walnut_veneer_01), and [plastered wall](https://polyhaven.com/a/plastered_wall_04). The cabinet was modeled with [Fluance RT82B](https://www.fluance.com/rt82b-reference-high-fidelity-vinyl-turntable-bamboo) as a construction reference, not as a branded replica. No manufacturer photos or live album artwork are included.
