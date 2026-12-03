# Rebuild the Windows desktop

This is a Windows 11 x64 restore guide, not a one-click installer or a backup of the original PC. Keep Explorer available while setting up Aether. Windots supplies configuration fragments, mods and targeted setup scripts; install or build the applications separately, and handle display and lighting choices on the new machine.

## Source and packages

The five links under [Sources](#sources) point to the current `main` branches for the desktop stack. The revisions below are the source snapshots checked for this guide, not download links or a record of installed binaries.

| Repository | Checked source | What to use |
| --- | --- | --- |
| Windots [1] | `efeaa981` | This guide, presets, and setup and rollback scripts. No application binaries. |
| Aether [2] | [`b9dd39c0`](https://github.com/donovan-yohan/Aether/commit/b9dd39c0d135451fe32c3cda11ef321c264354a9) | Source baseline for native Snipping Tool, the Caelestia launcher's **Open here** action, and **Open Floating**. This is not a qualification of installed binaries. The fork README links a stock upstream installer; the fork's launcher actions require a matched fork shell, Config plugin and WM. |
| Corner Lamp [3] | `91709e34` | Build from source with Rust 1.95 or later. |
| Desktop Ambilight [4] | `a75e9d7e` | Build Desktop Ambient with the .NET 8 SDK; obtain the portable 64-bit Windows build of OpenRGB 1.1 separately.[6] |
| Files [5] | `a607eec9` | Build the fork’s Release x64 `FilesDev` MSIX, not the older browsing branch or Store edition. Use the [signed package procedure](files-dev.md#signed-in-place-upgrade-and-rollback) for in-place upgrades. |

## Restore in this order

Install Git for Windows, then clone Windots from PowerShell:

```powershell
git clone https://github.com/donovan-yohan/windots.git
Set-Location windots
```

1. **Set up the daily tools.** Follow [Daily tools and rollback](daily-tools.md) for PowerShell, Windows Terminal, the optional PSReadLine block, and PowerToys Command Palette (`Win+Space`). Choose a local wallpaper. Apply the [Forest Mist palette](../aether/README.md#forest-mist-dark-palette) only after Aether is working.
2. **Start Aether manually.** Use Caelestia from an upstream package for a stock starting point, or build the fork shell for its launcher changes. For a standalone fork WM build, run the commands below from a disposable checkout of the **Aether** source, not Windots or the installed shell. In Aether Settings → Hyprland, select the resulting `bin` directory, enable **Hyprland window manager** and **Alt works like Super**, and leave **Run as administrator** off. If you have no `%USERPROFILE%\.config\hypr\hyprland.conf`, start with `installer/starter-hyprland.conf` from the Aether checkout. Check [native Snipping Tool](../aether/windows-workflows.md#windows-snipping-tool), [restore just the launcher settings](../aether/windows-workflows.md#restore-just-the-launcher-settings) on a compatible fork build, and check the launcher from two displays. The optional [Open Floating include](../aether/windows-workflows.md#no-console-open-floating) requires a matched, qualified chooser-enabled WM/client and current binding checks. Then apply the [Win+D include](../aether/README.md#show-desktop) without replacing `hyprland.conf`; on multiple monitors, check reveal and restore, that empty monitors stay put, and that intervening navigation cancels the return. [Pointer focus](../aether/README.md#pointer-focus) and [per-display workspace layouts](../aether/README.md#workspace-layouts-by-display) are optional.
3. **Set up Files Dev and verify Win+E.** Use the [fork's Release x64 package build and recovery procedure](files-dev.md#build-and-recover-the-fork-package). A development-only Visual Studio deployment or the Store edition is not an in-place upgrade for a signed FilesDev installation. Once the intended package is installed, follow [Files Dev with Aether](files-dev.md) to apply the theme and route Win+E. The Windots script configures an existing package; it does not install one.
4. **Build and place the lighting apps.** From the **Corner Lamp** checkout, run `cargo build --locked --release`, then open `target\release\corner-lamp.exe`. From the **Desktop Ambilight** checkout, run `dotnet publish DesktopAmbient.csproj -c Release -o app`, then open `app\DesktopAmbient.exe`. Keep `app` inside that checkout so it can find its layout and OpenRGB. Follow **Set up** and **Map your lights** in the Ambilight README for a new hardware layout, then use the [Windots feed and placement guide](../corner-lamp/README.md#set-up-the-feed-and-placement). Save the intended Y70 display and enable the feed in Corner Lamp; select **Corner Lamp (app only)** in Ambilight. Check that the LEDs follow the artwork, not the clock or desktop, and hold the last frame if the lamp closes. The optional PowerShell defaults script changes source settings in an existing layout; it does not map your LEDs.
5. **Add optional shell mods.** Install the [Y70 clock and demo widgets](../aether/README.md#hyte-y70-clock-and-demo-widgets) and [Shortcut Guide](../aether/shortcut-guide-families/README.md#install-and-open) in the signed-in user's Aether mods directory. Test them before adding optional shortcuts. Skip the Y70 mod without a matching display. [Edge gestures](../aether/edge-input/README.md) are a separate hardware procedure.
6. **Enable sign-in last.** Use the [Aether sign-in recipe](../aether/README.md#start-aether-and-aetherwm-at-windows-sign-in) for the `Caelestia` Run entry; the shell starts AetherWM, so do not register the WM separately. Use the [Corner Lamp sign-in recipe](../corner-lamp/README.md#optional-sign-in-launch) for its per-user Startup shortcut and enable **Start with Windows** in Desktop Ambient itself. If you want the [optional earlier logon tasks](../startup/README.md#aether-and-corner-lamp), migrate the normal Aether and Lamp entries rather than enabling both routes. Keep any [existing elevated RAM task](../startup/README.md#desktop-ambilight-and-openrgb) separate; do not add another OpenRGB startup entry. Sign out and back in to verify one instance of each enabled app, the shell and WM connection, the intended lamp display, and the lighting feed.

### Standalone AetherWM build (step 2)

Run this from the root of a fresh Aether checkout in PowerShell. Set `$out` to a new, writable directory outside the checkout (use a path without spaces), not your live installation. Keep its `bin` directory after removing the source checkout.

```powershell
$out = Read-Host 'New absolute build output path (no spaces)'
if ($out -notmatch '^[A-Za-z]:\\' -or $out -match '\s' -or (Test-Path -LiteralPath $out)) {
    throw 'Choose a new absolute path on a local drive, with no spaces.'
}
Copy-Item .\installer\build-aether-tiling.ps1 .\aetherwm\
Copy-Item .\installer\gnu-as .\aetherwm\gnu-as -Recurse
pwsh -NoProfile -File .\aetherwm\build-aether-tiling.ps1 -BuildOnly -Out $out
```

The builder uses Rust's Windows GNU toolchain and copies `aetherwm.exe` and `aetherwmc.exe` to `$out\bin`. It may offer to install Rust if it is missing. `-BuildOnly` does not enable the WM or create `hyprland.conf`.[2]

## Recover private settings separately

Keep the full Hyprland and Caelestia settings and keybinds, wallpaper files, saved monitor identities, lamp settings and solar location, and Ambilight `layout.json`, profiles and OpenRGB configuration outside Git. Keep local backups and build or install receipts there too. Re-select displays and verify LED mapping and permissions on the new machine rather than assuming the old hardware IDs still match.

[Shell trial plan](trial-plan.md), [results](trial-results.md), the [idle collector](../benchmark/Measure-Idle.ps1), and the [Win11Debloat receipt](../debloat/README.md) are optional references, not restore prerequisites. Keep raw measurements private. The checks above are for the reader to run on Windows; this guide does not record a live rebuild or hardware acceptance.

## Sources

[1] https://github.com/donovan-yohan/windots/tree/main
[2] https://github.com/donovan-yohan/Aether/tree/main
[3] https://github.com/donovan-yohan/corner-lamp/tree/main
[4] https://github.com/donovan-yohan/desktop-ambilight/tree/main
[5] https://github.com/donovan-yohan/Files/tree/main
[6] https://openrgb.org/releases.html
