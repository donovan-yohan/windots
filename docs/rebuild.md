# Rebuild the Windows desktop

This is a Windows 11 x64 restore guide, not a one-click installer or a backup of the original PC. Keep Explorer available while setting up Aether. Windots supplies configuration fragments, mods and targeted setup scripts; install or build the applications separately, and handle display and lighting choices on the new machine.

## Source and packages

The five links under [Sources](#sources) point to the current `main` branches for the desktop stack. The revisions below are the source snapshots checked for this guide, not download links or a record of installed binaries.

| Repository | Checked source | What to use |
| --- | --- | --- |
| Windots [1] | `efeaa981` | This guide, presets, and setup and rollback scripts. No application binaries. |
| Aether [2] | [`71064d0f`](https://github.com/donovan-yohan/Aether/commit/71064d0fd42d311f2ce0bbd74fe9bac02e4234f1) | Source baseline for the tab proxy fix, native Snipping Tool, the Caelestia launcher's **Open here** action, and **Open Floating**. This does not verify installed binaries. The stock installer linked in the fork README may not include the fix. The launcher actions require a matched fork shell, Config plugin and WM. |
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
2. **Start Aether manually.** Use Caelestia from an upstream package for a stock starting point, or build the fork shell for its launcher changes. Follow the [standalone AetherWM build](#standalone-aetherwm-build-step-2) below to keep hidden Windows tab proxies from taking a tile. Enable **Hyprland window manager** and **Alt works like Super**, and leave **Run as administrator** off. If you have no `%USERPROFILE%\.config\hypr\hyprland.conf`, start with `installer/starter-hyprland.conf` from the Aether checkout. Check [native Snipping Tool](../aether/windows-workflows.md#windows-snipping-tool), [restore just the launcher settings](../aether/windows-workflows.md#restore-just-the-launcher-settings) on a compatible fork build, and check the launcher from two displays. The optional [Open Floating include](../aether/windows-workflows.md#no-console-open-floating) requires a matched, qualified chooser-enabled WM/client and current binding checks. Then apply the [Win+D include](../aether/README.md#show-desktop) without replacing `hyprland.conf`; on multiple monitors, check reveal and restore, that empty monitors stay put, and that intervening navigation cancels the return. [Pointer focus](../aether/README.md#pointer-focus) and [per-display workspace layouts](../aether/README.md#workspace-layouts-by-display) are optional.
3. **Set up Files Dev and verify Win+E.** Use the [fork's Release x64 package build and recovery procedure](files-dev.md#build-and-recover-the-fork-package). A development-only Visual Studio deployment or the Store edition is not an in-place upgrade for a signed FilesDev installation. Once the intended package is installed, follow [Files Dev with Aether](files-dev.md) to apply the theme and route Win+E. The Windots script configures an existing package; it does not install one.
4. **Build and place the lighting apps.** From the **Corner Lamp** checkout, run `cargo build --locked --release`, then open `target\release\corner-lamp.exe`. From the **Desktop Ambilight** checkout, run `dotnet publish DesktopAmbient.csproj -c Release -o app`, then open `app\DesktopAmbient.exe`. Keep `app` inside that checkout so it can find its layout and OpenRGB. Follow **Set up** and **Map your lights** in the Ambilight README for a new hardware layout, then use the [Windots feed and placement guide](../corner-lamp/README.md#set-up-the-feed-and-placement). Save the intended Y70 display and enable the feed in Corner Lamp; select **Corner Lamp (app only)** in Ambilight. Check that the LEDs follow the artwork, not the clock or desktop, and hold the last frame if the lamp closes. The optional PowerShell defaults script changes source settings in an existing layout; it does not map your LEDs.
5. **Add optional shell mods.** Install the [Y70 clock and demo widgets](../aether/README.md#hyte-y70-clock-and-demo-widgets) and [Shortcut Guide](../aether/shortcut-guide-families/README.md#install-and-open) in the signed-in user's Aether mods directory. Test them before adding optional shortcuts. Skip the Y70 mod without a matching display. [Edge gestures](../aether/edge-input/README.md) are a separate hardware procedure.
6. **Enable sign-in last.** Use the [Aether sign-in recipe](../aether/README.md#start-aether-and-aetherwm-at-windows-sign-in) for the `Caelestia` Run entry; the shell starts AetherWM, so do not register the WM separately. Use the [Corner Lamp sign-in recipe](../corner-lamp/README.md#optional-sign-in-launch) for its per-user Startup shortcut and enable **Start with Windows** in Desktop Ambient itself. If you want the [optional earlier logon tasks](../startup/README.md#aether-and-corner-lamp), migrate the normal Aether and Lamp entries rather than enabling both routes. Keep any [existing elevated RAM task](../startup/README.md#desktop-ambilight-and-openrgb) separate; do not add another OpenRGB startup entry. Sign out and back in to verify one instance of each enabled app, the shell and WM connection, the intended lamp display, and the lighting feed.

### Standalone AetherWM build (step 2)

Use a fresh, full clone of [the Aether fork's `main`](https://github.com/donovan-yohan/Aether/tree/main), not Windots or an installed package. Run the whole block, including the outer braces, in PowerShell 7 (`pwsh`) from the Aether checkout root. Choose a new, writable output directory outside the checkout, not your live installation. Keep the output `bin` directory even if you delete the checkout.

```powershell
& {
    $ErrorActionPreference = 'Stop'
    git merge-base --is-ancestor 71064d0fd42d311f2ce0bbd74fe9bac02e4234f1 HEAD
    if ($LASTEXITCODE -ne 0) { throw 'Use a fresh Aether fork main checkout with the tab proxy fix.' }
    $out = Read-Host 'New absolute build output path (no spaces)'
    if ($out -notmatch '^[A-Za-z]:\\' -or $out -match '\s' -or (Test-Path -LiteralPath $out)) {
        throw 'Choose a new absolute path on a local drive, with no spaces.'
    }
    Copy-Item .\installer\build-aether-tiling.ps1 .\aetherwm\ -ErrorAction Stop
    Copy-Item .\installer\gnu-as .\aetherwm\gnu-as -Recurse -ErrorAction Stop
    pwsh -NoProfile -File .\aetherwm\build-aether-tiling.ps1 -FromSource -BuildOnly -Out $out
    if ($LASTEXITCODE -ne 0 -or !(Test-Path -LiteralPath "$out\bin\aetherwm.exe" -PathType Leaf) -or
        !(Test-Path -LiteralPath "$out\bin\aetherwmc.exe" -PathType Leaf)) {
        throw 'Build incomplete. Keep the current WM settings.'
    }
    "AetherWM folder: $out\bin"
}
```

The builder uses Rust's Windows GNU toolchain and may offer to install Rust. `-FromSource` skips packaged binaries. `-BuildOnly` does not enable the WM or create `hyprland.conf`.[2]

Only change the shell settings if the block prints **AetherWM folder**. Select that folder in Aether's Hyprland settings. If there is no folder picker, quit Aether and back up the active `windows.json` (normally `%USERPROFILE%\.config\caelestia\windows.json`). Set `komorebi` to the absolute folder with forward slashes, for example `C:/Tools/AetherWM/bin`, and `hyprlandWm` to `true`. Preserve the other settings. Start Aether again and check the running `aetherwm.exe` path before enabling sign-in.

With just one browser window tiled, open and switch tabs. The window should keep its whole tile. A separate browser window should still tile normally. The fork excludes `Windows.Internal.Shell.TabProxyWindow` on first placement and when restoring a layout. No extra `exec-once` rule is needed.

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
