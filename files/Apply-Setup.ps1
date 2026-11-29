#requires -Version 7.0
[CmdletBinding()]
param(
    [string]$AetherConfig = (Join-Path $env:USERPROFILE '.config\quickshell\aether')
)

$ErrorActionPreference = 'Stop'
$package = Get-AppxPackage -Name FilesDev
if (!$package) { throw 'Install the Files Dev package before applying its setup.' }
$aliasPath = Join-Path $env:LOCALAPPDATA 'Microsoft\WindowsApps\files-dev.exe'
if (!(Test-Path -LiteralPath $aliasPath)) { throw 'Enable the files-dev.exe app execution alias first.' }
$settingsDir = Join-Path $env:LOCALAPPDATA "Packages\$($package.PackageFamilyName)\LocalState\settings"
$settingsPath = Join-Path $settingsDir 'user_settings.json'
$keybindPath = Join-Path $env:LOCALAPPDATA 'caelestia\keybinds.json'
$hyprPath = Join-Path $env:USERPROFILE '.config\hypr\hyprland.conf'
$shortcutPath = Join-Path $env:APPDATA 'Microsoft\Windows\Start Menu\Programs\Open Windots Project in Files.lnk'
$backupName = '{0}-{1}' -f (Get-Date -Format 'yyyyMMdd-HHmmss'), ([guid]::NewGuid().ToString('N').Substring(0,8))
$backup = Join-Path $env:LOCALAPPDATA "windots\backups\files-$backupName"

function Set-ConfigFile([string]$Path, [string]$Content) {
    $directory = Split-Path -Parent $Path
    $null = New-Item -ItemType Directory -Path $directory -Force
    if (Test-Path -LiteralPath $Path) {
        if ((Get-Content -LiteralPath $Path -Raw) -ceq $Content) { return }
        $null = New-Item -Path $backup -ItemType Directory -Force
        Copy-Item -LiteralPath $Path -Destination $backup
    }
    $temp = Join-Path $directory ([IO.Path]::GetRandomFileName())
    try {
        [IO.File]::WriteAllText($temp, $Content, [Text.UTF8Encoding]::new($false))
        [IO.File]::Move($temp, $Path, $true)
    } finally {
        if ([IO.File]::Exists($temp)) { [IO.File]::Delete($temp) }
    }
}

$appearance = Get-Content -LiteralPath (Join-Path $PSScriptRoot 'appearance.json') -Raw | ConvertFrom-Json -AsHashtable
Add-Type -AssemblyName System.Drawing
$fonts = [Drawing.Text.InstalledFontCollection]::new()
try { $fontInstalled = $fonts.Families.Name -contains $appearance.AppThemeFontFamily } finally { $fonts.Dispose() }
if (!$fontInstalled) {
    $asset = Join-Path $AetherConfig 'assets\google-sans-flex\GoogleSansFlex-VariableFont_GRAD,ROND,opsz,slnt,wdth,wght.ttf'
    if (!(Test-Path -LiteralPath $asset -PathType Leaf)) { throw 'Google Sans Flex is missing. Install Aether or pass its config directory with -AetherConfig.' }
    $fontDir = Join-Path $env:LOCALAPPDATA 'Microsoft\Windows\Fonts'
    $null = New-Item -Path $fontDir -ItemType Directory -Force
    $fontPath = Join-Path $fontDir 'GoogleSansFlex-Aether-Variable.ttf'
    $fontKey = 'HKCU:\Software\Microsoft\Windows NT\CurrentVersion\Fonts'
    $fontLabel = 'Google Sans Flex (TrueType)'
    $null = New-Item -Path $fontKey -Force
    $registered = (Get-Item -LiteralPath $fontKey).GetValue($fontLabel)
    if ($registered -and $registered -ne $fontPath) { throw 'Google Sans Flex already has a different per-user registration.' }
    if (Test-Path -LiteralPath $fontPath) {
        if ((Get-FileHash -LiteralPath $fontPath).Hash -ne (Get-FileHash -LiteralPath $asset).Hash) { throw 'The existing font file differs from the Aether font.' }
    } else { Copy-Item -LiteralPath $asset -Destination $fontPath }
    $null = New-ItemProperty -LiteralPath $fontKey -Name $fontLabel -Value $fontPath -PropertyType String -Force
    Add-Type -Namespace Windots -Name FontInstaller -MemberDefinition @'
[System.Runtime.InteropServices.DllImport("gdi32.dll", CharSet=System.Runtime.InteropServices.CharSet.Unicode)]
public static extern int AddFontResourceEx(string path, uint flags, System.IntPtr reserved);
'@
    if ([Windots.FontInstaller]::AddFontResourceEx($fontPath, 0, [IntPtr]::Zero) -le 0) { throw 'Windows could not load Google Sans Flex.' }
}

$settings = if (Test-Path -LiteralPath $settingsPath) { Get-Content -LiteralPath $settingsPath -Raw | ConvertFrom-Json -AsHashtable } else { [ordered]@{} }
foreach ($entry in $appearance.GetEnumerator()) { $settings[$entry.Key] = $entry.Value }
Set-ConfigFile $settingsPath (($settings | ConvertTo-Json -Depth 100) + [Environment]::NewLine)

$keybinds = if (Test-Path -LiteralPath $keybindPath) { Get-Content -LiteralPath $keybindPath -Raw | ConvertFrom-Json -AsHashtable } else { [ordered]@{ extends = 'defaults'; binds = @() } }
$bind = [ordered]@{ keys = 'Super+E'; action = 'exec'; command = '"%WINDIR%\explorer.exe" files-dev:' }
$fileManagerBindings = @($keybinds.binds | Where-Object keys -eq 'Super+E')
if ($fileManagerBindings.Count -eq 1) {
    $fileManagerBindings[0].Clear()
    foreach ($entry in $bind.GetEnumerator()) { $fileManagerBindings[0][$entry.Key] = $entry.Value }
} else {
    $keybinds.binds = @($keybinds.binds | Where-Object keys -ne 'Super+E') + @($bind)
}
Set-ConfigFile $keybindPath (($keybinds | ConvertTo-Json -Depth 30) + [Environment]::NewLine)

if (Test-Path -LiteralPath $hyprPath) {
    $hypr = Get-Content -LiteralPath $hyprPath -Raw
    $fileManager = [regex]::new('(?m)^([ \t]*\$fileManager[ \t]*=[ \t]*)[^\r\n]*(\r?)$')
    if ($fileManager.Matches($hypr).Count -eq 1 -and $hypr -match '(?m)^[ \t]*bind[ \t]*=[ \t]*\$mainMod,[ \t]*E,[ \t]*exec,[ \t]*\$fileManager[ \t]*\r?$') {
        Set-ConfigFile $hyprPath $fileManager.Replace($hypr, '${1}explorer.exe files-dev:${2}', 1)
    }
}

$project = Split-Path -Parent $PSScriptRoot
$argsText = '"' + $project + '"'
$shell = New-Object -ComObject WScript.Shell
$shortcut = $shell.CreateShortcut($shortcutPath)
if ($shortcut.TargetPath -ne $aliasPath -or $shortcut.Arguments -ne $argsText) {
    if (Test-Path -LiteralPath $shortcutPath) {
        $null = New-Item -Path $backup -ItemType Directory -Force
        Copy-Item -LiteralPath $shortcutPath -Destination $backup
    }
    $shortcut.TargetPath = $aliasPath
    $shortcut.Arguments = $argsText
    $shortcut.WorkingDirectory = $project
    $shortcut.Save()
}

if (Test-Path -LiteralPath $backup) { "Backups saved to $backup" }
"Files Dev $($package.Version) setup applied."
