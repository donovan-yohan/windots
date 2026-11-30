#Requires -Version 5.1
[CmdletBinding(SupportsShouldProcess)]
param(
    [ValidateSet('Check', 'Enable', 'Disable')][string] $Mode = 'Check',
    [string] $AetherExe = (Join-Path $env:LOCALAPPDATA 'Programs\Aether Shell\Caelestia.exe')
)

$ErrorActionPreference = 'Stop'
if ($env:OS -ne 'Windows_NT') { throw 'Run on Windows as the account that uses Aether.' }
$exe = [IO.Path]::GetFullPath($AetherExe)
if ([IO.Path]::GetFileName($exe) -ine 'Caelestia.exe' -or $exe.Contains('"') -or $exe.Length -gt 258) {
    throw 'Select a Caelestia.exe path that fits the Windows Run entry.'
}
$command = '"' + $exe + '"'
# This is the same per-user value Aether Setup owns, not a second launcher.
$subkey = 'Software\Microsoft\Windows\CurrentVersion\Run'
$name = 'Caelestia'
$hive = [Microsoft.Win32.Registry]::CurrentUser

function Get-Entry {
    $key = $hive.OpenSubKey($subkey)
    if (!$key) { return 'Missing' }
    try {
        if ($name -notin $key.GetValueNames()) { return 'Missing' }
        if ($key.GetValueKind($name) -ne [Microsoft.Win32.RegistryValueKind]::String -or
            $key.GetValue($name) -ine $command) { return 'Conflict' }
        return 'Matches'
    } finally { $key.Dispose() }
}

function Get-Approval {
    $key = $hive.OpenSubKey('Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run')
    if (!$key) { return 'NoOverride' }
    try {
        if ($name -notin $key.GetValueNames()) { return 'NoOverride' }
        $value = $key.GetValue($name)
        # Windows owns this marker. Do not rewrite it or assume an unknown format is enabled.
        if ($value -is [byte[]] -and $value.Length -gt 0) {
            if ($value[0] -in 2, 6) { return 'Allowed' }
            if ($value[0] -in 3, 7) { return 'Disabled' }
        }
        return 'Unknown'
    } finally { $key.Dispose() }
}

function Get-SetupProblems {
    $package = Split-Path -Parent $exe
    foreach ($file in @($exe, (Join-Path $package 'qs\qsw.exe'), (Join-Path $package 'qs\qs.exe'))) {
        if (!(Test-Path -LiteralPath $file -PathType Leaf)) { "Missing $file" }
    }
    $settingsPath = Join-Path $env:USERPROFILE '.config\caelestia\windows.json'
    if (!(Test-Path -LiteralPath $settingsPath -PathType Leaf)) {
        'Aether settings have not been created. Start Aether and configure its AetherWM directory first.'
        return
    }
    try { $settings = Get-Content -LiteralPath $settingsPath -Raw | ConvertFrom-Json }
    catch { 'Aether settings are not valid JSON.'; return }
    if ($settings.runAsAdmin -eq $true) { 'Turn off Run as administrator in Aether settings before enabling startup.' }
    if ($settings.shellConfig -and $settings.shellConfig -ine 'aether') { 'Select the aether shell configuration first.' }
    $wm = $settings.komorebi
    if ($wm -isnot [string] -or !$wm -or ![IO.Path]::IsPathRooted($wm)) {
        'Configure the installed AetherWM bin directory in Aether settings.'
        return
    }
    foreach ($name in @('aetherwm.exe', 'aetherwmc.exe')) {
        $file = Join-Path $wm $name
        if (!(Test-Path -LiteralPath $file -PathType Leaf)) { "Missing $file" }
    }
}

$entry = Get-Entry
$approval = Get-Approval
$problems = @(Get-SetupProblems)
if ($Mode -eq 'Enable' -and $problems.Count) { throw ($problems -join "`n") }
if ($Mode -ne 'Check' -and $entry -eq 'Conflict') { throw 'The existing Caelestia Run entry has a different type or command. It was not changed.' }
if ($Mode -eq 'Enable' -and $approval -in 'Disabled', 'Unknown') {
    throw 'Windows Startup Apps has not allowed Caelestia. Check it in Settings; this script does not overwrite Windows approval state.'
}
if ($Mode -eq 'Enable' -and $entry -eq 'Missing' -and $PSCmdlet.ShouldProcess('HKCU Run: Caelestia', 'Register Aether sign-in startup')) {
    $key = $hive.CreateSubKey($subkey)
    try {
        if ($name -in $key.GetValueNames()) { throw 'The Caelestia Run entry appeared during setup; check it before retrying.' }
        $key.SetValue($name, $command, [Microsoft.Win32.RegistryValueKind]::String)
    } finally { $key.Dispose() }
    if ((Get-Entry) -ne 'Matches') { throw 'Could not verify the Caelestia Run entry.' }
}
if ($Mode -eq 'Disable' -and $entry -eq 'Matches' -and $PSCmdlet.ShouldProcess('HKCU Run: Caelestia', 'Remove Aether sign-in startup')) {
    $key = $hive.OpenSubKey($subkey, $true)
    try {
        if ((Get-Entry) -ne 'Matches') { throw 'The Caelestia Run entry changed before removal.' }
        $key.DeleteValue($name, $true)
    } finally { $key.Dispose() }
    if ((Get-Entry) -ne 'Missing') { throw 'Could not verify that the Caelestia Run entry was removed.' }
}
[pscustomobject]@{
    Launcher = $exe
    Entry = Get-Entry
    WindowsApproval = Get-Approval
    SetupProblems = $problems
}
