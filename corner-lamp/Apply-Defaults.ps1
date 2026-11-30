#Requires -Version 7.5
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string] $LayoutPath,
    [Parameter(Mandatory)][string] $BackupDirectory
)
$ErrorActionPreference = 'Stop'
if (Get-Process -Name DesktopAmbient,corner-lamp -ErrorAction SilentlyContinue) {
    throw 'Exit Desktop Ambient and Corner Lamp before applying the defaults.'
}

$item = Get-Item -LiteralPath $LayoutPath
if ($item -isnot [IO.FileInfo] -or $item.Name -ne 'layout.json' -or
    ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
    throw 'Select the existing Desktop Ambient layout.json, not a directory or link.'
}
$path = $item.FullName
$prior = [IO.File]::ReadAllBytes($path)
$utf8 = [Text.UTF8Encoding]::new($false, $true)
$layout = $utf8.GetString($prior).TrimStart([char]0xFEFF) | ConvertFrom-Json -AsHashtable -DateKind String -NoEnumerate
if ($layout -isnot [System.Collections.IDictionary] -or $layout['Groups'] -isnot [array] -or
    $layout['Groups'].Count -eq 0) {
    throw 'An existing layout with at least one LED group is required.'
}
$defaults = Get-Content -LiteralPath (Join-Path $PSScriptRoot 'desktop-ambient-source.json') -Raw |
    ConvertFrom-Json -AsHashtable -NoEnumerate
if ($defaults -isnot [System.Collections.IDictionary] -or
    (@($defaults.psbase.Keys | Sort-Object) -join ',') -cne 'Monitor,MonitorHardwareId,StartLightsOnOpen,UseCornerLampFeed,WindowSource' -or
    $defaults['UseCornerLampFeed'] -isnot [bool] -or !$defaults['UseCornerLampFeed'] -or
    $defaults['StartLightsOnOpen'] -isnot [bool] -or !$defaults['StartLightsOnOpen'] -or
    $null -ne $defaults['WindowSource'] -or $null -ne $defaults['Monitor'] -or $null -ne $defaults['MonitorHardwareId']) {
    throw 'Unexpected source defaults.'
}
foreach ($key in $defaults.psbase.Keys) {
    if (@($layout.psbase.Keys | Where-Object { $_ -ieq $key -and $_ -cne $key }).Count) {
        throw 'A source field uses unexpected casing. Select the source in the Desktop Ambient UI instead.'
    }
    $layout[$key] = $defaults[$key]
}
# Fail before any write rather than truncating unrelated layout data at the JSON depth limit.
$updated = ($layout | ConvertTo-Json -Depth 100 -WarningAction Stop) + "`r`n"
$bytes = $utf8.GetBytes($updated)

$backupPath = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($BackupDirectory)
if (Test-Path -LiteralPath $backupPath) { throw 'Use a fresh backup directory.' }
[void][IO.Directory]::CreateDirectory($backupPath)
$backup = Join-Path $backupPath 'layout.json'
$backupStream = [IO.File]::Open($backup, [IO.FileMode]::CreateNew, [IO.FileAccess]::Write)
try { $backupStream.Write($prior, 0, $prior.Length) } finally { $backupStream.Dispose() }
$priorHash = [Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($prior))
if ((Get-FileHash -LiteralPath $backup -Algorithm SHA256).Hash -cne $priorHash) { throw 'Backup readback failed.' }

$temp = "$path.$([guid]::NewGuid().ToString('N')).tmp"
try {
    [IO.File]::WriteAllBytes($temp, $bytes)
    if ((Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash -cne $priorHash) {
        throw 'The layout changed before replacement. No layout was written by this script.'
    }
    [IO.File]::Replace($temp, $path, [NullString]::Value)
    if ((Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash -cne
        [Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($bytes))) {
        throw 'Layout readback differs from the staged update. Check for another writer before restoring the backup.'
    }
} finally {
    if ([IO.File]::Exists($temp)) { [IO.File]::Delete($temp) }
}
'APPLIED_DEFAULTS'
