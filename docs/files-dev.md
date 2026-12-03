# Set up Files Dev with Aether

Use the [Files fork's main branch](https://github.com/donovan-yohan/Files/tree/main) with the `FilesDev` package and `files-dev.exe` alias. The browsing fixes, native launcher packaging and opt-in Caelestia theme are included in the [source used for FilesDev 4.3.4.11](https://github.com/donovan-yohan/Files/commit/a607eec9142ea79a6508762a3b12d5adbdf801bc). The setup script configures an existing installation; it does not install that package.

1. Close Files Dev.
2. From the windots checkout, run this command in PowerShell 7.

   ```powershell
   .\files\Apply-Setup.ps1
   ```

3. If AetherWM is running, reload its Hyprland configuration or restart AetherWM. Aether Shell reloads its own keybinds when the file changes.
4. Press **Win+E** to open Files Dev. Check the sidebar and font. Open **Open Windots Project in Files** from Start to verify the project shortcut.

The script merges [the appearance settings](../files/appearance.json) into Files Dev and uses the copy of Google Sans Flex bundled with Aether. It routes the Aether Shell shortcut through `files-dev:`. AetherWM has a separate shortcut and can intercept Win+E when it runs. The script updates `$fileManager` when the AetherWM config uses the standard `$mainMod, E, exec, $fileManager` binding. For a custom binding, set its command to `explorer.exe files-dev:`.

Before replacing an existing file, the script puts a copy under `%LOCALAPPDATA%\windots\backups`. Close Files Dev and restore those copies to undo the setup. Reload AetherWM after restoring its configuration.

## Build and recover the fork package

The source and packages are separate. No fork release asset is assumed here. The checked Release x64 build was made from [`a607eec9142ea79a6508762a3b12d5adbdf801bc`](https://github.com/donovan-yohan/Files/commit/a607eec9142ea79a6508762a3b12d5adbdf801bc), not from the Store package, an older browse branch, or a Debug deployment. The [upstream build guide](https://files.community/docs/contributing/building-from-source) covers the Visual Studio workloads; use the fork's `global.json` and `Directory.Packages.props` for its versions. The checked build used .NET SDK 10.0.403, x64 Visual Studio Build Tools MSBuild 18.4, C++/MSVC tools, and the Windows 10.0.26100 SDK. Use PowerShell 7 with the x64 Visual Studio developer environment initialized, and an isolated source checkout, not an installed app folder.

### Build an unsigned x64 MSIX

1. Clone `https://github.com/donovan-yohan/Files.git` into a local folder where you can create a sibling directory (for example, a new workspace in your user profile). If the checkout's parent is read-only, make a fresh clone in a writable workspace rather than running the build as administrator. In that checkout, run `git switch --detach a607eec9142ea79a6508762a3b12d5adbdf801bc`. Check the clean source and `dotnet --version`. For a later revision, use that revision's SDK and build inputs rather than carrying these pins forward.
2. For an **in-place** upgrade, read the intended user's existing `Get-AppxPackage -Name FilesDev` registration first. Keep the package name, family, publisher, architecture and `files-dev` protocol. In the isolated checkout only, set `Identity.Publisher` and `Identity.Version` in `src/Files.App/Package.appxmanifest` to the installed publisher and an explicitly assigned higher version, with the original bytes saved outside the build directory. The source manifest's stock publisher and version are not automatically suitable for an existing private installation. No private publisher, certificate, or version assignment is shipped here. For an unsigned build unrelated to an existing installation, leave the source identity unchanged.
3. From the **Files** root, create a fresh output directory beside the checkout. Use an ordinary local checkout path, not one through a junction or symlink. The parent directory path must not contain a comma, semicolon, or percent sign because it becomes a build property value. Build the native Launcher first and restore the otherwise out-of-graph Server before packaging. Abort on any nonzero exit:

   ```powershell
   $location = Get-Location
   if ($location.Provider.Name -ne 'FileSystem') { throw 'Start in the Files checkout.' }
   $src = [IO.Path]::TrimEndingDirectorySeparator([IO.Path]::GetFullPath($location.ProviderPath))
   $parent = [IO.Path]::GetDirectoryName($src)
   if (-not $parent) { throw 'Use a checkout below the drive root.' }
   if ($parent -match '[,;%]') {
       throw 'Use a checkout parent path without a comma, semicolon, or percent sign.'
   }
   for ($path = $src; $path; $path = [IO.Path]::GetDirectoryName($path)) {
       $dir = Get-Item -LiteralPath $path -Force -ErrorAction Stop
       if (-not $dir.PSIsContainer -or ($dir.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
           throw 'Use a checkout whose directory and ancestors are not junctions or symlinks.'
       }
   }
   $out = [IO.Path]::Combine($parent, ('FilesDev-package-' + [guid]::NewGuid().ToString('N')))
   if (Test-Path -LiteralPath $out) { throw 'Output already exists. Run the block again.' }
   try { [IO.Directory]::CreateDirectory($out) | Out-Null }
   catch { throw "Cannot create the package output at '$out': $($_.Exception.Message)" }
   Write-Host "MSIX output: $out"
   $common = @('-p:Platform=x64', '-p:Configuration=Release', '-m:1', '-nr:false')
   $env:SENTRY_AUTH_TOKEN = ''
   $env:SENTRY_UPLOAD_SYMBOLS = 'false'
   MSBuild.exe src/Files.App.Launcher/Files.App.Launcher.vcxproj -restore @common
   if ($LASTEXITCODE -ne 0) { throw 'Native launcher build failed.' }
   dotnet msbuild src/Files.App.Server/Files.App.Server.csproj -t:Restore @common
   if ($LASTEXITCODE -ne 0) { throw 'Server restore failed.' }
   dotnet build src/Files.App/Files.App.csproj @common `
       -p:AppxBundle=Never -p:GenerateAppxPackageOnBuild=true `
       -p:UapAppxPackageBuildMode=SideloadOnly "-p:AppxPackageDir=$out/" `
       -p:AppxPackageSigningEnabled=false -p:UseSharedCompilation=false
   if ($LASTEXITCODE -ne 0) { throw 'MSIX build failed.' }
   ```

4. Restore the exact source manifest if you applied an identity overlay, including after a failed build. Under `$out`, find the single `Files.App_<version>_x64.msix` (the checked build wrote it in a versioned `_Test` subdirectory). Hash the MSIX and inspect `AppxManifest.xml` inside it. Verify the `FilesDev` identity against the intended install. Check that `Files.exe`, `Files.App.Server/Files.App.Server.exe`, `Files.App.Server.winmd`, and `Assets/FilesOpenDialog/Files.App.Launcher.exe` are present and match their build outputs. The last member is the required native helper; a managed build alone does not provide it. No experimental Open/Save picker DLL is needed. This produces an unsigned package, not a click-to-install upgrade.

### Signed in-place upgrade and rollback

- Before changing anything, retain and hash the **currently installed version's** exact signed MSIX and prove that its manifest and payload match the registration. A previous operation's rollback is not necessarily the rollback for the next operation. Keep a private copy of the settings and package-specific install receipt. Never uninstall, reset, change package family, or use the separate `Files` package as rollback.
- Sign the candidate with the approved signing identity for that package publisher. Verify both archives with Windows SDK `signtool verify /pa`, their recorded signer and SHA-256, and check the packed publisher, architecture and versions. A signed file with an untrusted chain does not pass. If a private leaf is required, use only the separately authorized, least-scope trust procedure for that leaf and restore the original trust state; do not import a root or copy private keys to Windots. Test any downgrade via `Add-AppxPackage -ForceUpdateFromAnyVersion` on a disposable equivalent setup before relying on it. Stop if either archive is unavailable, untrusted, wrong-family, or the rollback route is unverified.
- For an authorized update, run the scoped `Add-AppxPackage -Path <verified-msix> -ForceTargetApplicationShutdown` operation in the intended signed-in Windows account. A Session 0 SSH shell is not the signed-in desktop. Use normal, non-elevated `files-dev:` activation separately from any authorized privileged install or trust work. Read back the registration, installed payload and running app; check Win+E, preserved settings, and that stock Files and the existing file-manager association were not replaced. A freshly bundled launcher does not by itself change an existing association. Do not rerun Windots setup just to upgrade an already-configured installation.

## Edit the Caelestia theme

For an already configured installation, exit Files Dev fully, run `.\Set-AppPalette.ps1 -App Files` in PowerShell 7.5 or newer, and reopen with Win+E. Add `-WhatIf` for a preview, even while Files is running. This colors the file area, sidebar, toolbar, menus and interaction states without reinstalling fonts, changing shortcuts or replacing your tab layout. It backs up each changed settings file beside the original. Restore those backups with Files closed to undo, or merge only the color keys back if you have made later edits.

The two presets, [appearance.json](../files/appearance.json) and [caelestia-style.json](../files/caelestia-style.json), use colors from [Aether Forest Mist](../aether/themes/forest-mist-dark.json). This is a saved theme, not a running watcher. When revising the palette, run `python -m unittest test_app_palette` from the repository root to check both native presets against the shell roles.

| Field | Controls |
| --- | --- |
| `cornerRadius`, `panelRadius` | Controls, tab chrome, menus, and the floating sidebar, in device-independent pixels |
| `padding` | Icon spacing in tabs and inset around context-menu content |
| `surfaceInset` | Gap above the floating sidebar and the file toolbar |
| `accent`, `onAccent`, `selected`, `hover`, `pressed` | Accent, selected and hovered surfaces, and pressed states |
| `panel`, `outline` | Context-menu background and border |
| `motionMilliseconds`, `overshoot`, `overshootAt` | Duration, amount, and peak position of the animation for context menus and tab switches. Set duration to `0` for no theme motion. |
| `iconPack` | `MaterialRounded` for sidebar navigation, pinned folders, and common locations or `Windows` for the Files defaults |

The current preset uses Aether's medium control radius and padding, its small surface spacing, and the active bar radius. The animation uses the 350 ms expressive-fast duration and approximates the curve with its peak position and amount. These values are a one-time copy.

The Material Rounded option uses Aether's bundled Material Symbols Rounded font when available. To use a copy at another location, pass its font file with `-MaterialRoundedFont`. Windows supplies the folder and file-type icons in the file list. Remove `caelestia-style.json` from the Files Dev `LocalState\settings` folder and reopen the app to disable the theme extensions.
