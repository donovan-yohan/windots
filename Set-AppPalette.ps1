#requires -Version 7.5
[CmdletBinding(SupportsShouldProcess)]
param([Parameter(Mandatory)][ValidateSet('Terminal','Files')][string]$App)

$ErrorActionPreference = 'Stop'
$packageName = if ($App -eq 'Terminal') { 'Microsoft.WindowsTerminal' } else { 'FilesDev' }
$package = @(Get-AppxPackage -Name $packageName)
if ($package.Count -ne 1) { throw "Expected one installed $packageName for this user." }
$state = Join-Path $env:LOCALAPPDATA "Packages/$($package[0].PackageFamilyName)/LocalState"

function Read-Preset($Relative) {
    Get-Content -Raw -LiteralPath (Join-Path $PSScriptRoot $Relative) | ConvertFrom-Json -AsHashtable -DateKind String
}
function Plan-Update($Path, [scriptblock]$Edit) {
    if (!(Test-Path -LiteralPath $Path -PathType Leaf)) { throw "Missing $Path. Run the app and complete its initial setup first." }
    if ((Get-Item -LiteralPath $Path -Force).Attributes -band [IO.FileAttributes]::ReparsePoint) { throw "Refusing linked file: $Path" }
    $bytes = [IO.File]::ReadAllBytes($Path)
    $text = [Text.UTF8Encoding]::new($false,$true).GetString($bytes).TrimStart([char]0xfeff)
    # Do not silently strip JSONC comments/trailing commas or coerce unrelated data.
    $original = [System.Text.Json.Nodes.JsonNode]::Parse($text)
    $data = ConvertFrom-Json $text -AsHashtable -DateKind String
    if ($data -isnot [System.Collections.IDictionary]) { throw "Expected an object in $Path" }
    $roundtrip = [System.Text.Json.Nodes.JsonNode]::Parse((ConvertTo-Json -InputObject $data -Depth 100 -WarningAction Stop))
    if (![System.Text.Json.Nodes.JsonNode]::DeepEquals($original,$roundtrip)) { throw "Cannot losslessly merge $Path" }
    & $Edit $data
    $new = (ConvertTo-Json -InputObject $data -Depth 100 -WarningAction Stop) + [Environment]::NewLine
    if (![System.Text.Json.Nodes.JsonNode]::DeepEquals($original,[System.Text.Json.Nodes.JsonNode]::Parse($new))) {
        [pscustomobject]@{Path=$Path; Before=[Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($bytes)); Text=$new}
    }
}
if ($App -eq 'Terminal') {
    $preset = Read-Preset 'terminal/Forest-Mist.json'
    $plan = @(Plan-Update (Join-Path $state 'settings.json') { param($data)
        foreach ($key in 'themes','schemes') {
            if ($data.Contains($key) -and $data[$key] -isnot [array]) { throw "Expected a Terminal $key array" }
            $owned = $preset[$key][0]
            $data[$key] = @($data[$key] | Where-Object { $null -ne $_ -and $_.name -ne $owned.name }) + @($owned)
        }
        $name = $preset.schemes[0].name
        $data.theme = $preset.themes[0].name
        if ($null -eq $data.profiles) { $data.profiles = @{} }
        if ($data.profiles -isnot [System.Collections.IDictionary]) { throw 'Expected the current Terminal profiles format' }
        if ($null -eq $data.profiles.defaults) { $data.profiles.defaults = @{} }
        $data.profiles.defaults.colorScheme = $name
        foreach ($profile in $data.profiles.list) {
            if ($profile.colorScheme -ceq 'Rainlight Walnut Night') { $profile.colorScheme = $name }
            elseif ($profile.colorScheme -is [System.Collections.IDictionary]) {
                foreach ($mode in 'light','dark') { if ($profile.colorScheme[$mode] -ceq 'Rainlight Walnut Night') { $profile.colorScheme[$mode] = $name } }
            }
        }
    })
} else {
    $appearance = Read-Preset 'files/appearance.json'
    $style = Read-Preset 'files/caelestia-style.json'
    $plan = @(Plan-Update (Join-Path $state 'settings/user_settings.json') { param($data)
        $data.AppThemeMode = 'Dark'
        foreach ($key in $appearance.Keys) { if ($key -like '*BackgroundColor' -and $appearance[$key]) { $data[$key] = $appearance[$key] } }
    }; Plan-Update (Join-Path $state 'settings/caelestia-style.json') { param($data)
        foreach ($key in 'accent','onAccent','selected','hover','pressed','panel','outline') { $data[$key] = $style[$key] }
    })
    if ($plan.Count -and !$WhatIfPreference -and (Get-Process -Name Files -ErrorAction SilentlyContinue | Where-Object { $_.Path -and $_.Path.StartsWith($package[0].InstallLocation + '\',[StringComparison]::OrdinalIgnoreCase) })) {
        throw 'Exit Files Dev completely before applying. No settings were changed.'
    }
}
if (!$plan.Count) { "$App palette already matches."; return }
foreach ($item in $plan) {
    if (!$PSCmdlet.ShouldProcess($item.Path,"Apply $App Forest Mist colors")) { continue }
    $id = [guid]::NewGuid().ToString('N'); $temp = "$($item.Path).$id.tmp"; $backup = "$($item.Path).before-forest-mist-$id.bak"
    try {
        [IO.File]::WriteAllText($temp,$item.Text)
        if ((Get-FileHash -LiteralPath $item.Path).Hash -ne $item.Before) { throw "Settings changed during setup: $($item.Path)" }
        [IO.File]::Replace($temp,$item.Path,$backup)
        if ([IO.File]::ReadAllText($item.Path) -cne $item.Text -or (Get-FileHash -LiteralPath $backup).Hash -ne $item.Before) { throw 'Settings readback mismatch; keep the backup.' }
        "Updated $($item.Path); backup: $backup"
    } finally { if ([IO.File]::Exists($temp)) { [IO.File]::Delete($temp) } }
}
