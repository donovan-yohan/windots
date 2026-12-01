# Shortcut Guide Families

This Aether / Caelestia user mod opens a keyboard shortcut reference on the focused display. Its centered search field searches the full inventory before you scroll. The board uses the shell's typography, theme and reduced-motion preference. Press Escape or click outside to close. Results are for reference only; Enter does not run an action.

The guide distinguishes AetherWM, Caelestia shell actions, Aether utilities and [documented Windows defaults](windows-shortcut-sources.md). It can show configured AetherWM bindings reported by `hyprctl -j binds`, which does not prove those chords are registered or delivered. The shell parser's configuration fallback is separate from that report. The guide applies the fork's configured Alt alias rule and retains mouse, release and submap distinctions. It does not add unbound Linux defaults.

An action family groups parameter variants such as switching workspaces, without merging different operations such as switching and moving a window. Ranges describe only complete sets of matching numeric chords. Every variant remains searchable by action, chord and optional local tags. Tags, if used, stay in `shortcut-guide/tags.json` under the installed mods directory; don't copy another user's file.

Search `add workspace` for the manual AetherWM terminal command; it is not a hotkey or a Windows virtual desktop. The configured workspace overview shortcut also explains how to move a tiled window from the overview on builds that support drag.

## Install and open

1. In the signed-in Aether user's `%USERPROFILE%\.config\caelestia\user\mods`, create the `shortcut-guide-families` subdirectory. If replacing an existing install, close the guide, stop Aether, and save the previous guide and its dependency files outside the mods directory first. Do not overwrite unrelated mods or settings.
2. Copy `GuideBoard.qml`, `GuideCard.qml`, `GuideGrid.qml`, `GuideSource.qml`, `Masonry.js`, `ShortcutFamilies.js`, `ShortcutIndex.js`, and `WindowsShortcuts.js` into the `shortcut-guide-families` subdirectory. Copy `ShortcutGuide.qml` into `mods` itself, not into that subdirectory. Do not install this README or the tests.
3. Start Aether. Run `qs ipc call shortcutguide status` and confirm `layout` is `masonry-families`. If needed, use `qs ipc call user rescan` to rediscover mods. Use `qs ipc --pid <PID> call …` when targeting a specific running Aether instance.
4. Open via `qs ipc call shortcutguide open`. To open with Win+H, configure a single `Super+H` binding in Aether's Keybinds for action `ipc`, target `shortcutguide`, function `open`; keep an identical existing binding and do not override a different binding. This is optional and replaces Windows voice typing only while Aether owns that chord. No keybinds file is shipped.

To roll back, stop Aether, remove the installed entrypoint and the dependency files listed here, and restore only any files saved for this change. If you added a shortcut for the guide, remove only that binding. Preserve any local tags, then start Aether again.

## Test

From this directory, run `node --test test-*.cjs` with Node.js. This exercises the actual JavaScript modules for packing and viewport selection, Windows defaults, provenance, aliases, local tags and action families. It does not certify Windows key delivery or focus. For an interactive check, open the guide from a focused editor, search `Alt+4` and `side by side`, check that Enter triggers no action, then press Escape and confirm typing returns to that editor.
