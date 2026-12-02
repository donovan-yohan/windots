# Teahouse and Spiral Stair desktop art

| Display | Mount | What it restores |
| --- | --- | --- |
| XP-Pen `Artist 24 Pro` | `teahouse_solar_room_3` | Four Blender lighting plates, a woven lamp and live shelf clock, and a Qt Quick 3D turntable with an album label, controls and tonearm. Uses Aether's Players, Audio and Time services. |
| Samsung `LC34G55T` | `samsung_spiral_stair` | The original 1440 × 3440 Spiral Stair portrait export and its Qt loader. |

The Artist uses `teahouse_solar_clock_3` for same-day sunrise and sunset supplied by Aether, with a local-hour fallback. Both mounts require a unique matching model and enabled wallpaper. Samsung also requires portrait orientation. The LG and other displays keep the stock wallpaper or their existing WorkspaceAppearance profiles. This package contains no LG forest assets, source, or loader. To use an image you have rights to, select it through Aether's existing wallpaper settings; there is no custom local-plate mode in this package.

## Restore on Windows

Use Python 3.12+ and Git for Windows. Aether needs its background, service and Quickshell IPC modules and Qt Quick 3D from the **same Qt build** as the shell. `restore.py` accepts the exact [Aether PR #12 WorkspaceAppearance background](https://github.com/donovan-yohan/Aether/blob/87cf4a2937b8502575408c26a1aa1304f495ae29/shell/modules/background/Background.qml) (also verified against the byte-identical PR merge candidate), [legacy stock at `3515b53`](https://github.com/donovan-yohan/Aether/blob/3515b534a34a2780a2bff47e0cc18fc205f97e38/shell/modules/background/Background.qml), the public Bamboo mount from Windots `3e6f677d`, or either installed output from this package (LF or CRLF). The WorkspaceAppearance route retains the stock `Wallpaper` host and its screen binding; the Samsung loader sits above both workspace art plates on the matching portrait display. Artist retains its separate turntable loader and clock handoff.

With Aether closed and your configuration backed up, from the Windots root:

```powershell
$shell = Join-Path $HOME '.config\quickshell\aether'
python .\aether\teahouse-desktop\restore.py --shell $shell
python .\aether\teahouse-desktop\restore.py --shell $shell --apply
```

The first command is read-only. The second verifies the recognized route and all 52 payload files, installs missing files only, reads the assets back, and patches `Background.qml`. The exact prior route is saved beside it as `Background.before-teahouse-v3.qml.backup`. A local routing edit or asset conflict is a refusal, not permission to delete it. Leave a personalized installation in place and review the closest `background*.patch` manually if necessary. This restore does not change global wallpaper, monitor configuration, media settings, or startup state.

Start Aether and check `qs ipc call teahouse status`, `qs ipc call samsungReadingRoom status`, and `qs ipc call teahouseSky status`. The first two should report `ready` on their matched displays. The third reports light phase and solar availability. Use `qs ipc --pid <PID> call …` if more than one shell is running.

To undo, close Aether and confirm `Background.qml` still matches the expected output in `manifest.json` after normalizing CRLF to LF: `workspace_appearance_mounted_background` for PR #12, or `mounted_background` for legacy/Bamboo. Replace it with the exact v3 backup and move the consumed backup aside. Do not overwrite later edits. The restored files can remain inactive; the earlier Bamboo files are not removed when migrating from that route.

## Editable art and provenance

- **Artist:** `art/Teahouse-Woven-Lamp-and-Tall-Clock.blend` is the editable room, lamp and clock lighting scene for the day-cycle lineage, with timeline markers from sunrise to night. It reopens with the same scene inventory, camera and packed textures after local path metadata is removed. The four runtime lighting plates and related PNGs retain their original decoded pixels; private Blender/EXIF metadata is omitted. Active QML, JavaScript, meshes, GLSL and the compiled `shafts.frag.qsb` are included. The original editable shaft shader and a one-command rebuild of every final plate are not included.
- **Samsung:** `art/Spiral-Stair-Generated-Original.png` is the generated raster source. The portrait export and `ReadingRoom.qml` are byte-identical to the earlier public package and the installed mount. There is no layered source and no desktop capture.
- **Earlier Bamboo:** The previously published Bamboo Blender scene, seated render, linear OBJ parts, `teahouse_bamboo_readout/` and fixture are included for editing and comparison, not installed by default. The Blender copy removes local path residue. `art/convert_parts.py` converts the archived OBJ parts using PySide6 6.10.2 Balsam; stage `obj/` and the archived `Scene.js` in `runtime/` under a scratch output directory and pass that directory to the script.

The routing patches modify Aether's background and are distributed under [AGPL-3.0](LICENSE-AGPL-3.0). Doto is under the [SIL Open Font License](modules/background/teahouse_solar_room_3/Doto-OFL.txt). The Blender materials include Poly Haven's CC0 [bamboo veneer](https://polyhaven.com/a/bamboo_veneer), [black walnut veneer](https://polyhaven.com/a/black_walnut_veneer_01), and [plastered wall](https://polyhaven.com/a/plastered_wall_04). The [Fluance RT82B](https://www.fluance.com/rt82b-reference-high-fidelity-vinyl-turntable-bamboo) and [IKEA MISTERHULT](https://www.ikea.com/gb/en/p/misterhult-table-lamp-bamboo-handmade-90437629/) were modeling references. No manufacturer photographs, live album art, private configuration, or logs are included.

## Verification

`test/verify-restore.py` exercises PR #12 stock, legacy stock and Bamboo with disposable targets: dry run, apply, repeat, refusal of local edits/conflicts/links, exact undo, and reapply. `test/verify-qt.py` exercises the actual role bindings, LG stock fallback, and both live components with inert service fixtures. It requires PySide6 and a graphics backend that supports Qt Quick 3D. The PR #12 screen binding and Samsung depth are checked structurally. These checks do not deploy or qualify the package on physical Windows displays.
