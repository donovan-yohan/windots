# Win11Debloat

[Observed settings](observed-2026.10.30.json) records the saved configuration of the interactive [Win11Debloat 2026.10.30](https://github.com/Raphire/Win11Debloat/releases/tag/2026.10.30) pass. It includes an app-removal selection. Review every package and switch on a fresh installation before importing or applying it. The tool logged a successful system restore point and saved its registry backup.

This configuration records intent and the selected app IDs. Installation and deprovisioning vary by Windows build and account. The current Windows installation still reports Windows Store, Terminal, Gaming Services, Xbox Identity Provider, Game Bar, Notepad, WSL and Command Palette.

The earlier per-user cleanup reduced Windows suggestions and lock-screen tips. Windows sign-in approval was disabled for Notion and Edge background prelaunch. Those two startup decisions are separate from the Win11Debloat configuration and can be applied or reverted in Settings → Apps → Startup.

The [optional startup profile](../startup/README.md#optional-sign-in-apps) removes the Steam and Figma Agent sign-in entries and the MEGAsync Startup shortcut, and keeps Discord. Both scripts back up the original entries locally and do not uninstall any apps.

After the interactive pass, Windows Location Services were restored by removing the Win11Debloat `DisableLocation` policy value under `HKLM\SOFTWARE\Policies\Microsoft\Windows\LocationAndSensors`. Its backup recorded that value as absent before debloat. The device consent was already set to Allow and the location service was running. Skip the location-disable switch when replaying this setup.

Keep the tool's backups and transcripts under the local application data directory. Review the privacy, browser, and AI policies before repeating those choices. App packages can require reinstalling after a removal even when registry settings are restored.
