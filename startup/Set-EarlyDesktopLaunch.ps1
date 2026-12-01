#Requires -Version 5.1
[CmdletBinding(SupportsShouldProcess)]
param(
    [ValidateSet('Check', 'Enable', 'Restore')][string] $Mode = 'Check',
    [Parameter(Mandatory)][ValidateSet('Aether', 'CornerLamp')][string] $App,
    [string] $AetherExe = (Join-Path $env:LOCALAPPDATA 'Programs\Aether Shell\Caelestia.exe')
)

$ErrorActionPreference = 'Stop'
if ($env:OS -ne 'Windows_NT') { throw 'Run on Windows as the desktop user.' }
$sid = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
$taskName = 'Windots - Early ' + $(if ($App -eq 'Aether') { 'Aether Shell' } else { 'Corner Lamp' })
$taskPath = '\'
$taskDescription = 'Windots early sign-in v1: ' + $App
$aetherSetup = Join-Path $PSScriptRoot '..\aether\Set-SignInStartup.ps1'
$startup = [Environment]::GetFolderPath('Startup')
if (!$startup) { throw 'The per-user Startup folder is unavailable.' }
$link = Join-Path $startup 'Corner Lamp.lnk'
$savedLink = Join-Path $env:LOCALAPPDATA 'Windots\early-desktop-v1\Corner Lamp.lnk'

function Get-Sid([string] $name) {
    if ($name -match '^S-1-') { return $name }
    ([Security.Principal.NTAccount]$name).Translate([Security.Principal.SecurityIdentifier]).Value
}

function Get-OrdinaryFile([string] $path, [string] $name) {
    $item = Get-Item -LiteralPath $path
    if ($item -isnot [IO.FileInfo] -or $item.Name -ine $name -or
        ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) { throw "Expected an ordinary $name file." }
    $item
}

function Get-LampLink([string] $path) {
    $item = Get-OrdinaryFile $path 'Corner Lamp.lnk'
    $shortcut = (New-Object -ComObject WScript.Shell).CreateShortcut($item.FullName)
    $target = Get-OrdinaryFile $shortcut.TargetPath 'corner-lamp.exe'
    if ($shortcut.Arguments -or !$shortcut.WorkingDirectory -or
        !(Test-Path -LiteralPath $shortcut.WorkingDirectory -PathType Container)) {
        throw 'Expected a Corner Lamp Startup shortcut with no arguments and an existing working directory.'
    }
    [pscustomobject]@{Exe = $target.FullName; Directory = $shortcut.WorkingDirectory; Hash = (Get-FileHash -LiteralPath $path).Hash}
}

function Get-Task {
    Get-ScheduledTask -TaskPath $taskPath | Where-Object TaskName -eq $taskName
}

function Assert-Task($task, $launch) {
    if (!$task) { throw 'The early sign-in task is missing.' }
    $action = @($task.Actions | Where-Object { $_ })
    $trigger = @($task.Triggers | Where-Object { $_ })
    if ($task.Description -cne $taskDescription -or (Get-Sid $task.Principal.UserId) -ne $sid -or
        $task.Principal.LogonType -ne 'Interactive' -or $task.Principal.RunLevel -ne 'Limited' -or
        $action.Count -ne 1 -or $action[0].Execute -ine $launch.Exe -or $action[0].Arguments -or
        $action[0].WorkingDirectory -ine $launch.Directory -or $task.Settings.Priority -ne 3 -or
        !$task.Settings.Enabled -or $task.Settings.MultipleInstances -ne 'IgnoreNew' -or
        $task.Settings.ExecutionTimeLimit -ne 'PT0S' -or $task.Settings.DisallowStartIfOnBatteries -or
        $task.Settings.StopIfGoingOnBatteries -or
        $trigger.Count -ne 1 -or $trigger[0].CimClass.CimClassName -ne 'MSFT_TaskLogonTrigger' -or
        !$trigger[0].Enabled -or (Get-Sid $trigger[0].UserId) -ne $sid -or
        ($trigger[0].Delay -and $trigger[0].Delay -ne 'PT0S')) {
        throw 'The same-named task does not match the Windots launch contract. It was not changed.'
    }
}

if ($App -eq 'Aether') {
    $aether = & $aetherSetup -Mode Check -AetherExe $AetherExe
    if ($aether.Entry -eq 'Conflict') { throw 'Aether has a nonstandard Run entry.' }
    $launch = [pscustomobject]@{Exe = $aether.Launcher; Directory = Split-Path -Parent $aether.Launcher}
    $legacyPresent = $aether.Entry -eq 'Matches'
    if ($Mode -ne 'Check' -and ($aether.SetupProblems.Count -or $aether.WindowsApproval -in 'Disabled', 'Unknown')) {
        throw 'Aether setup or Windows Startup approval is not ready. Run aether/Set-SignInStartup.ps1 in Check mode.'
    }
} else {
    $legacyPresent = Test-Path -LiteralPath $link
    $hasBackup = Test-Path -LiteralPath $savedLink
    if (!$legacyPresent -and !$hasBackup) { throw 'Create the normal Corner Lamp Startup shortcut before migrating it.' }
    $launch = Get-LampLink $(if ($legacyPresent) { $link } else { $savedLink })
    if ($hasBackup -and (Get-LampLink $savedLink).Hash -cne $launch.Hash) { throw 'Corner Lamp shortcut changed since backup.' }
    if ($Mode -eq 'Enable') {
        $approvalKey = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey('Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\StartupFolder')
        $approved = if ($approvalKey) {
            try { ,$approvalKey.GetValue('Corner Lamp.lnk') } finally { $approvalKey.Dispose() }
        }
        if ($null -ne $approved -and ($approved -isnot [byte[]] -or $approved.Length -eq 0 -or $approved[0] -notin 2, 6)) {
            throw 'Enable Corner Lamp in Windows Startup Apps before migrating it.'
        }
    }
}

$task = Get-Task
if ($task) { Assert-Task $task $launch }
if ($Mode -eq 'Enable' -and $legacyPresent -and $PSCmdlet.ShouldProcess($taskName, 'Move the existing launch to an immediate sign-in task')) {
    if ($App -eq 'CornerLamp' -and !$hasBackup) {
        [void][IO.Directory]::CreateDirectory((Split-Path -Parent $savedLink))
        [IO.File]::Copy($link, $savedLink, $false)
        if ((Get-LampLink $savedLink).Hash -cne $launch.Hash) { throw 'Corner Lamp shortcut backup differs.' }
    }
    $created = !$task
    try {
        if ($created) {
            $action = New-ScheduledTaskAction -Execute $launch.Exe -WorkingDirectory $launch.Directory
            $trigger = New-ScheduledTaskTrigger -AtLogOn -User $sid
            $principal = New-ScheduledTaskPrincipal -UserId $sid -LogonType Interactive -RunLevel Limited
            $settings = New-ScheduledTaskSettingsSet -Priority 3 -MultipleInstances IgnoreNew -ExecutionTimeLimit ([TimeSpan]::Zero) -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries
            Register-ScheduledTask -TaskPath $taskPath -TaskName $taskName -Description $taskDescription -Action $action -Trigger $trigger -Principal $principal -Settings $settings | Out-Null
        }
        Assert-Task (Get-Task) $launch
        if ($App -eq 'Aether') {
            $result = & $aetherSetup -Mode Disable -AetherExe $AetherExe
            if ($result.Entry -ne 'Missing') { throw 'Aether Run entry was not removed.' }
        } else {
            if ((Get-LampLink $link).Hash -cne $launch.Hash) { throw 'The Startup shortcut changed during migration.' }
            [IO.File]::Delete($link)
            if (Test-Path -LiteralPath $link) { throw 'Corner Lamp Startup shortcut was not removed.' }
        }
    } catch {
        # Keep the verified replacement if the legacy launch was already removed.
        $legacyStillPresent = if ($App -eq 'Aether') { (& $aetherSetup -Mode Check -AetherExe $AetherExe).Entry -eq 'Matches' } else { Test-Path -LiteralPath $link }
        if ($created -and $legacyStillPresent) {
            $candidate = Get-Task
            if ($candidate) {
                Assert-Task $candidate $launch
                Unregister-ScheduledTask -TaskPath $taskPath -TaskName $taskName -Confirm:$false
            }
        }
        throw
    }
} elseif ($Mode -eq 'Enable' -and !$legacyPresent -and !$task) {
    throw 'No existing launch is enabled to migrate.'
}

if ($Mode -eq 'Restore' -and $task -and $PSCmdlet.ShouldProcess($taskName, 'Restore the original launch and remove the Windots task')) {
    if (!$legacyPresent) {
        if ($App -eq 'Aether') {
            $result = & $aetherSetup -Mode Enable -AetherExe $AetherExe
            if ($result.Entry -ne 'Matches') { throw 'Aether Run entry was not restored.' }
        } else {
            [IO.File]::Copy($savedLink, $link, $false)
            if ((Get-LampLink $link).Hash -cne $launch.Hash) { throw 'The restored Corner Lamp shortcut differs.' }
        }
    }
    Assert-Task (Get-Task) $launch
    Unregister-ScheduledTask -TaskPath $taskPath -TaskName $taskName -Confirm:$false
    if (Get-Task) { throw 'The early sign-in task is still registered.' }
}

$legacy = if ($App -eq 'Aether') { (& $aetherSetup -Mode Check -AetherExe $AetherExe).Entry -eq 'Matches' } else { Test-Path -LiteralPath $link }
$task = Get-Task
if ($task) { Assert-Task $task $launch }
[pscustomobject]@{App = $App; EarlyTask = [bool]$task; LegacyLaunch = $legacy; TaskPriority = if ($task) { $task.Settings.Priority } else { $null }}
