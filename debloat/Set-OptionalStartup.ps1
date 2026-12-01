#Requires -Version 5.1
[CmdletBinding(SupportsShouldProcess)]
param([ValidateSet('Check', 'Disable', 'Restore')][string] $Mode = 'Check')

$ErrorActionPreference = 'Stop'
if ($env:OS -ne 'Windows_NT') { throw 'Run on Windows as the signed-in user.' }
$subkey = 'Software\Microsoft\Windows\CurrentVersion\Run'
$hive = [Microsoft.Win32.Registry]::CurrentUser
$backup = Join-Path $env:LOCALAPPDATA 'Windots\optional-startup-v1.json'
$targets = [ordered]@{
    Steam = '^"[^"\r\n]+\\steam\.exe" -silent$'
    'Figma Agent' = '^"[^"\r\n]+\\figma_agent\.exe"$'
}

function Read-Entries($key) {
    $result = @{}
    foreach ($name in $targets.Keys) {
        if ($name -notin $key.GetValueNames()) { continue }
        if ($key.GetValueKind($name) -ne [Microsoft.Win32.RegistryValueKind]::String -or
            [string]$key.GetValue($name) -inotmatch $targets[$name]) {
            throw "Unexpected $name Run entry. No changes made to that entry."
        }
        $result[$name] = [string]$key.GetValue($name)
    }
    $result
}

function Read-Backup {
    $item = Get-Item -LiteralPath $backup
    if ($item -isnot [IO.FileInfo] -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
        throw 'Expected an ordinary startup backup file.'
    }
    $entries = [IO.File]::ReadAllText($backup) | ConvertFrom-Json
    $result = @{}
    foreach ($entry in $entries.PSObject.Properties) {
        if ($entry.Name -notin $targets.Keys -or $entry.Value -isnot [string] -or
            $entry.Value -inotmatch $targets[$entry.Name]) { throw 'Invalid startup backup.' }
        $result[$entry.Name] = $entry.Value
    }
    if (!$result.Count) { throw 'Empty startup backup.' }
    $result
}

$key = $hive.OpenSubKey($subkey, ($Mode -ne 'Check' -and !$WhatIfPreference))
if (!$key) { throw 'The per-user Run key does not exist.' }
try {
    $before = Read-Entries $key
    if ($Mode -eq 'Disable' -and $before.Count -and $PSCmdlet.ShouldProcess('Steam and Figma Agent', 'Back up and remove matching Run entries')) {
        if (!(Test-Path -LiteralPath $backup)) {
            [void][IO.Directory]::CreateDirectory((Split-Path -Parent $backup))
            $bytes = [Text.Encoding]::UTF8.GetBytes(($before | ConvertTo-Json -Compress))
            $stream = [IO.File]::Open($backup, [IO.FileMode]::CreateNew)
            try { $stream.Write($bytes, 0, $bytes.Length) } finally { $stream.Dispose() }
        }
        $saved = Read-Backup
        $current = Read-Entries $key
        foreach ($name in $targets.Keys) {
            if ($before[$name] -cne $current[$name] -or ($before.ContainsKey($name) -and $before[$name] -cne $saved[$name])) {
                throw 'The current Run entries do not match the backup or inspection. No entries removed.'
            }
        }
        foreach ($name in $before.Keys) { $key.DeleteValue($name, $true) }
        if ((Read-Entries $key).Count) { throw 'Optional startup removal did not read back.' }
    }
    if ($Mode -eq 'Restore') {
        $saved = Read-Backup
        foreach ($name in $saved.Keys) {
            if ($before.ContainsKey($name) -and $before[$name] -cne $saved[$name]) {
                throw "The current $name entry conflicts with the backup. No entries restored."
            }
        }
        if ($PSCmdlet.ShouldProcess('Steam and Figma Agent', 'Restore backed-up Run entries')) {
            foreach ($name in $saved.Keys) {
                if ($name -notin $key.GetValueNames()) { $key.SetValue($name, $saved[$name], 'String') }
            }
            $after = Read-Entries $key
            foreach ($name in $saved.Keys) { if ($after[$name] -cne $saved[$name]) { throw "Could not verify $name." } }
        }
    }
    $current = Read-Entries $key
    [pscustomobject]@{
        SteamRunEntry = $current.ContainsKey('Steam')
        FigmaAgentRunEntry = $current.ContainsKey('Figma Agent')
        BackupPresent = Test-Path -LiteralPath $backup -PathType Leaf
    }
} finally { $key.Dispose() }
