# Desktop startup order

Use these optional settings after [Aether/AetherWM](../aether/README.md#start-aether-and-aetherwm-at-windows-sign-in) and [Corner Lamp/Desktop Ambilight](../corner-lamp/README.md) each launch normally. The Windows shell, drivers, and existing services still start in their normal order. Task Scheduler can request an immediate user logon launch, but can't promise that these apps finish before every other app.

## Aether and Corner Lamp

From the Windots checkout, use Windows PowerShell as the account that uses the desktop:

```powershell
.\startup\Set-EarlyDesktopLaunch.ps1 -App Aether -Mode Check
.\startup\Set-EarlyDesktopLaunch.ps1 -App CornerLamp -Mode Check
.\startup\Set-EarlyDesktopLaunch.ps1 -App Aether -Mode Enable
.\startup\Set-EarlyDesktopLaunch.ps1 -App CornerLamp -Mode Enable
```

Each command migrates one existing, recognized launch to a user-specific, no-delay logon task. The task starts the same executable with **Above Normal** CPU scheduling, never High or Realtime. Aether stays non-elevated and retains ownership of AetherWM; no independent WM launch is registered. The Corner Lamp shortcut is backed up byte-for-byte before removal. The normal Run entry or shortcut is removed only after the replacement reads back. Use `-Mode Restore` for each app to restore its original entry instead. Do not enable the original shortcuts alongside the tasks. If an app update recreates a legacy entry, `-Mode Check` will show both; re-run `-Mode Enable` to remove the duplicate if it still matches.

Verify after actually signing out and back in: one instance of each app, AetherWM connected to the shell, Corner Lamp on its saved display. Measure from Explorer start to the initial launch, and separately to the first visible frame. An enabled task or a live priority boost isn't a boot measurement.

## Desktop Ambilight and OpenRGB

Use the existing **Desktop Ambient RAM** task if your installation already uses it to get access to RAM lighting. Leave **Start with Windows** enabled in Desktop Ambilight; that app's existing Run entry calls the task when Windows invokes it. Changing task priority does not change that trigger or the RAM privilege boundary. OpenRGB is still started by Ambilight when its selected source produces a valid frame; don't add it to Startup. The lighting feed, shutdown order, and layout are unchanged.

To switch the existing RAM task from the default background priority to Above Normal and boost the six running desktop-stack processes once, set `$lampExe` and `$ambientExe` to the actual installed paths and `$desktopSession` to the active console session ID (`quser`):

```powershell
.\startup\Set-DesktopPriority.ps1 -LampExe $lampExe -AmbientExe $ambientExe -SessionId $desktopSession -Mode Check
.\startup\Set-DesktopPriority.ps1 -LampExe $lampExe -AmbientExe $ambientExe -SessionId $desktopSession -Mode Apply
```

Use the same Windows account in an elevated PowerShell for `Apply` when Desktop Ambilight and OpenRGB are elevated. The script doesn't launch or restart any process. The priority changes to running processes last for those process lifetimes. The two early tasks and the RAM task priority persist; Windows does not automatically pass Above Normal to child processes, so this does not permanently change the priorities of Quickshell, AetherWM or OpenRGB. Use `-Mode RestoreTaskPriority` to return the RAM task to the default; existing processes return to their launch defaults the next time they start.

## Optional sign-in apps

Use [Set-OptionalStartup.ps1](../debloat/Set-OptionalStartup.ps1) to remove only the standard Steam and Figma Agent entries from the current user's Run key. This leaves Discord, app files, and running instances alone. The app can re-create its Run entry if its own startup setting is re-enabled.

```powershell
.\debloat\Set-OptionalStartup.ps1 -Mode Check
.\debloat\Set-OptionalStartup.ps1 -Mode Disable
# To undo:
.\debloat\Set-OptionalStartup.ps1 -Mode Restore
```

Use [Set-MegaSyncStartup.ps1](../debloat/Set-MegaSyncStartup.ps1) to remove the current user's `MEGAsync.lnk` from Startup without exiting MEGAsync or disabling its updater. Once MEGAsync is closed or Windows restarts, sync will resume when you open it yourself. If MEGA recreates the shortcut, turn off its own start-with-Windows setting or reapply the script if the shortcut still matches.

```powershell
.\debloat\Set-MegaSyncStartup.ps1 -Mode Check
.\debloat\Set-MegaSyncStartup.ps1 -Mode Disable
# To undo:
.\debloat\Set-MegaSyncStartup.ps1 -Mode Restore
```

Keep the original local backup in `%LOCALAPPDATA%\Windots`. The Windows wallpaper and lock screen aren't modified by any of these scripts.
