# Daily tools

Install [PowerShell](https://learn.microsoft.com/powershell/scripting/install/installing-powershell-on-windows) and [Files](https://files.community/docs/getting-started/install) with WinGet:

```powershell
winget install --id Microsoft.PowerShell --exact --source winget
winget install --id FilesCommunity.Files --exact --source winget
```

This setup was exercised with PowerShell 7.7.0, PSReadLine 2.4.5, Windows Terminal 1.24, Files 4.3 and Command Palette 0.13.13096.

## Terminal

1. Copy [Walnut-Night.json](../terminal/Walnut-Night.json) into `%LOCALAPPDATA%\Microsoft\Windows Terminal\Fragments\RainlightDesk\Walnut-Night.json`. Restart Windows Terminal.
2. Choose the PowerShell 7 `pwsh.exe` profile as the default. Select **Rainlight Walnut Night**, use Cascadia Mono, and leave acrylic off. The scheme can also be selected in the WSL Terminal profile.
3. Back up the PowerShell 7 profile and append the [optional PSReadLine block](../terminal/PSReadLine-Walnut.ps1). Its predictions use local command history. Check **Ctrl+R** and **F2** in a fresh tab.

The live check opened PowerShell 7 inside Terminal with history predictions enabled, Ctrl+R bound to reverse history search and F2 bound to change the prediction view. Replay and completion from the keyboard should be checked with a disposable command. Keep the previous Terminal settings and PowerShell profile for rollback.

## Command Palette

Enable Command Palette in PowerToys and give it a distinct hotkey. This PC uses **Win+Space**. Choose compact search box, the monitor with the focused window, Dark, Mica, and custom amber `#D9A76E` at 20% intensity. Keep the Dock off and ignore the activation shortcut in fullscreen.

[Appearance settings](../command-palette/appearance.json) records the values for the tested Command Palette version. Use the app's settings to set them on a fresh install. Keep its full settings and bookmarks local.

Use the built-in Terminal profiles and Apps entries. To browse the same project with either file manager, create two Start shortcuts with the project path in the arguments:

- **Open Windots Project** runs `explorer.exe`.
- **Open Windots Project in Files** runs the installed Files alias `files-stable.exe`.

For the dual-boot workflow, a Start shortcut calling `shutdown.exe /r /t 0` requests an ordinary restart into the current firmware default. Give it the name **Restart to Default OS** and only invoke it when ready to reboot.

## Files

Use a separate Files launch option and keep Explorer available through Win+E and normal folder links. In Files, export settings and open the settings file from **Settings → Advanced**. Quit Files before merging the documented keys in [the appearance fragment](../files/appearance.json). Relaunch to verify the folder and colors. Restore the original settings file while Files is closed to undo the appearance.

Files and Explorer both opened the same local project during the trial. The Windows desktop still uses its native file manager. Check any network location or workflow you rely on before making Files your everyday file browser.
