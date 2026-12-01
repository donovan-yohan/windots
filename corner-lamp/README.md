# Corner Lamp + Desktop Ambilight

Use Corner Lamp's app-only lighting feed with Desktop Ambilight while the Aether clock and widgets stay outside the capture. This setup is for compatible Windows builds of Corner Lamp and Desktop Ambient that support the CLF2 loopback feed (`127.0.0.1:47973`). It does not install either app or ship binaries.

## Set up the feed and placement

1. Open Corner Lamp directly with no arguments. Right-click the Corner Lamp icon in the Windows notification area and choose **Preferences**. If the artwork already has keyboard focus, `Ctrl+,` also opens the controls. Save your own HYTE Y70 as the fullscreen display and enable **Publish lamp colors to Desktop Ambient**. The app saves a Windows monitor identity, not a numbered display; if the saved panel is missing, it opens windowed. After a driver or display change, select the intended panel again. Set any Follow the Sun location locally; this recipe does not configure it.
2. In Desktop Ambilight, keep your existing LED layout and select **Corner Lamp (app only)**, not a display or arbitrary window. Enable **Start lights on open** if you want LEDs to start on the first fresh lamp frame. With the app-only source selected, check that the LEDs follow the lamp and hold their last frame when the lamp closes instead of falling back to screen capture.
3. Optionally apply the same Desktop Ambient source settings to an existing `layout.json` with PowerShell 7.5 or later. Quit both apps first (including Desktop Ambient in the tray). Set `$layoutPath` to the layout your installation uses and `$backupDirectory` to a new local directory outside Git. With neither app nor another tool writing the layout, run from this directory:

   ```powershell
   .\Apply-Defaults.ps1 -LayoutPath $layoutPath -BackupDirectory $backupDirectory
   ```

   Only the five source/start fields in `desktop-ambient-source.json` change; LED groups, orientation, calibration and other layout settings are retained. The script backs up the original bytes before replacing the file. Restart Desktop Ambient normally, reopen its settings and check the app-only source and the feed. To roll back, exit both apps again and replace the updated layout with the saved `layout.json` from the backup. Restore any lamp choices separately in the app's controls.

## Optional sign-in launch

From the intended signed-in Windows user, use PowerShell 7.5 or later without elevation. Set `$lampExe` to the full path to the installed `corner-lamp.exe`, and `$releaseExeSha256` to its trusted executable digest from your build or release receipt (not the ZIP digest):

```powershell
.\Enable-Startup.ps1 -LampExe $lampExe -ExpectedSha256 $releaseExeSha256
```

This creates a normal per-user `Corner Lamp.lnk` with no arguments, or checks the existing link's target, working directory and arguments without overwriting it. Check **Startup Apps** for its enabled state; the script does not change it or prove a fresh sign-in. Remove that one link from `shell:startup` to undo. If the app moves, remove the old link before recreating it. Do not add another sign-in trigger. Configure Desktop Ambient's sign-in option in the app; leave any existing elevated RAM integration separate. This recipe does not create or replace Run keys or scheduled tasks.

For an earlier sign-in launch, [migrate the existing shortcut to the optional Windots task](../startup/README.md). Do not keep both routes active.

Keep the live layout, backups, saved display identifiers, preferences, and release/install receipts outside Git.

To check the defaults script without a live layout, run `python corner-lamp/test_apply_defaults.py` from the repository root with Python 3.9+ and PowerShell 7.5+ (`pwsh`) on `PATH`. Quit both apps first; the fixture exercises the same process guard as a regular run. It does not create Startup shortcuts.
