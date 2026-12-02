# Daily tools

Install [PowerShell](https://learn.microsoft.com/powershell/scripting/install/installing-powershell-on-windows) and [Files](https://files.community/docs/getting-started/install) with WinGet:

```powershell
winget install --id Microsoft.PowerShell --exact --source winget
winget install --id FilesCommunity.Files --exact --source winget
```

This setup was exercised with PowerShell 7.7.0, PSReadLine 2.4.5, Windows Terminal 1.24, Files 4.3 and Command Palette 0.13.13096.

## Terminal

From the Windots checkout in PowerShell 7.5 or newer, run `.\Set-AppPalette.ps1 -App Terminal -WhatIf` to preview, then omit `-WhatIf` to apply. Open a new tab and check the tab strip, cursor, selection and ANSI colors. The preset sets the default scheme and migrates explicit **Rainlight Walnut Night** profile colors; other profile overrides, fonts, key bindings, shell commands and the default profile are preserved. The [old Walnut scheme](../terminal/Walnut-Night.json) remains available.

The script targets stable packaged Terminal and backs up the original settings beside `settings.json` before replacing it. For hand-edited JSONC it refuses to discard comments: instead merge the two named entries from [Forest-Mist.json](../terminal/Forest-Mist.json) into `schemes` and `themes`, set `profiles.defaults.colorScheme` and the top-level `theme` to `Aether Forest Mist`, and switch profiles that explicitly select Walnut. Do not replace your settings with the preset file. To undo, restore the printed backup if there have been no later edits, or undo just those appearance keys.

The [optional historical PSReadLine block](../terminal/PSReadLine-Walnut.ps1) is separate. Applying the Terminal palette does not change your PowerShell profile, prediction colors or history behavior.

The live check opened PowerShell 7 inside Terminal with history predictions enabled, Ctrl+R bound to reverse history search and F2 bound to change the prediction view. Replay and completion from the keyboard should be checked with a disposable command. Keep the previous Terminal settings and PowerShell profile for rollback.

## Command Palette

Enable Command Palette in PowerToys and give it a distinct hotkey. This PC uses **Win+Space**. Choose compact search box, the monitor with the focused window, Dark, Mica, and custom amber `#D9A76E` at 20% intensity. Keep the Dock off and ignore the activation shortcut in fullscreen.

[Appearance settings](../command-palette/appearance.json) records the values for the tested Command Palette version. Use the app's settings to set them on a fresh install. Keep its full settings and bookmarks local.

Use the built-in Terminal profiles and Apps entries. To browse the same project with either file manager, create two Start shortcuts with the project path in the arguments:

- **Open Windots Project** runs `explorer.exe`.
- **Open Windots Project in Files** runs the fork through `files-dev.exe`.

For the dual-boot workflow, a Start shortcut calling `shutdown.exe /r /t 0` requests an ordinary restart into the current firmware default. Give it the name **Restart to Default OS** and only invoke it when ready to reboot.

## Files

Follow [Files Dev with Aether](files-dev.md) to apply the palette and font and bind Win+E. The **Open Windots Project** shortcut provides a direct route to Explorer.

## Wallpaper

Keep the active image in a durable folder under Pictures and apply it as the Windows desktop background. The Windows background can restore at sign-in without starting a trial shell or Wallpaper Engine. If changing wallpaper tools, first check the saved image, placement (such as Span), and sign-in behavior on each display.

For an adaptive trial, start with separate day and warm-night images. A future helper could select local images around sunrise and sunset, then add clear and rainy variants using [Open-Meteo's forecast fields](https://open-meteo.com/en/docs). Apply an image only when the selection changes, and retain the current image on a weather lookup failure. Keep personal location settings and wallpaper assets outside Git.
