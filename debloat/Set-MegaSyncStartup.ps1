#Requires -Version 5.1
[CmdletBinding(SupportsShouldProcess)]
param([ValidateSet('Check', 'Disable', 'Restore')][string] $Mode = 'Check')

$ErrorActionPreference = 'Stop'
if ($env:OS -ne 'Windows_NT') { throw 'Run on Windows as the desktop user.' }
$startup = [Environment]::GetFolderPath('Startup')
if (!$startup -or ![IO.Directory]::Exists($startup)) { throw 'The per-user Startup folder is unavailable.' }
$name = 'MEGAsync.lnk'
$link = Join-Path $startup $name
$backup = Join-Path $env:LOCALAPPDATA 'Windots\megasync-startup-v1\MEGAsync.lnk'

function Read-LinkHash([string] $path) {
    if (!(Test-Path -LiteralPath $path)) { return }
    $item = Get-Item -LiteralPath $path -Force
    if ($item -isnot [IO.FileInfo] -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
        throw 'Expected an ordinary MEGAsync shortcut.'
    }
    $shortcut = (New-Object -ComObject WScript.Shell).CreateShortcut($item.FullName)
    if (!$shortcut.TargetPath -or [IO.Path]::GetFileName($shortcut.TargetPath) -ine 'MEGAsync.exe' -or $shortcut.Arguments) {
        throw 'The MEGAsync shortcut has an unexpected target or arguments. It was not changed.'
    }
    (Get-FileHash -LiteralPath $path).Hash
}

$original = Read-LinkHash $link
$saved = Read-LinkHash $backup
if ($original -and $saved -and $original -cne $saved) { throw 'The current shortcut differs from the backup.' }

if ($Mode -eq 'Disable' -and $original -and $PSCmdlet.ShouldProcess($link, 'Back up and remove the MEGAsync Startup shortcut')) {
    if (!$saved) {
        [void][IO.Directory]::CreateDirectory((Split-Path -Parent $backup))
        [IO.File]::Copy($link, $backup, $false)
    }
    if ((Read-LinkHash $backup) -cne $original -or (Read-LinkHash $link) -cne $original) {
        throw 'Shortcut or backup changed during inspection. The Startup shortcut was not removed.'
    }
    [IO.File]::Delete($link)
    if (Test-Path -LiteralPath $link) { throw 'The MEGAsync Startup shortcut was not removed.' }
}
if ($Mode -eq 'Restore' -and !$original) {
    if (!$saved) { throw 'No MEGAsync Startup shortcut backup exists.' }
    if ($PSCmdlet.ShouldProcess($link, 'Restore the original MEGAsync Startup shortcut')) {
        if ((Read-LinkHash $backup) -cne $saved) { throw 'The backup changed during inspection.' }
        [IO.File]::Copy($backup, $link, $false)
        if ((Read-LinkHash $link) -cne $saved) { throw 'The restored MEGAsync Startup shortcut differs from the backup.' }
    }
}

[pscustomobject]@{
    StartupShortcut = [bool](Read-LinkHash $link)
    BackupPresent = [bool](Read-LinkHash $backup)
}
