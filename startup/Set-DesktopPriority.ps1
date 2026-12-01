#Requires -Version 5.1
[CmdletBinding(SupportsShouldProcess)]
param(
    [ValidateSet('Check', 'Apply', 'RestoreTaskPriority')][string] $Mode = 'Check',
    [Parameter(Mandatory)][string] $LampExe,
    [Parameter(Mandatory)][string] $AmbientExe,
    [Parameter(Mandatory)][ValidateRange(1, 2147483647)][int] $SessionId,
    [string] $AetherExe = (Join-Path $env:LOCALAPPDATA 'Programs\Aether Shell\Caelestia.exe')
)

$ErrorActionPreference = 'Stop'
if ($env:OS -ne 'Windows_NT') { throw 'Run on Windows as the desktop user.' }

function Get-Exe([string] $path, [string] $name) {
    $item = Get-Item -LiteralPath $path
    if ($item -isnot [IO.FileInfo] -or $item.Name -ine $name -or
        ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) { throw "Expected an ordinary $name file." }
    $item.FullName
}

$aether = Get-Exe $AetherExe 'Caelestia.exe'
$ambient = Get-Exe $AmbientExe 'DesktopAmbient.exe'
$ambientRoot = Split-Path (Split-Path -Parent $ambient) -Parent
$settingsPath = Join-Path $env:USERPROFILE '.config\caelestia\windows.json'
$wm = ([IO.File]::ReadAllText($settingsPath) | ConvertFrom-Json).komorebi
if (!$wm -or ![IO.Path]::IsPathRooted($wm)) { throw 'Aether is not configured to use an installed AetherWM.' }
$expected = [ordered]@{
    'Caelestia.exe' = $aether
    'qsw.exe' = Get-Exe (Join-Path (Split-Path -Parent $aether) 'qs\qsw.exe') 'qsw.exe'
    'aetherwm.exe' = Get-Exe (Join-Path $wm 'aetherwm.exe') 'aetherwm.exe'
    'corner-lamp.exe' = Get-Exe $LampExe 'corner-lamp.exe'
    'DesktopAmbient.exe' = $ambient
    'OpenRGB.exe' = Get-Exe (Join-Path $ambientRoot 'vendor\OpenRGB\OpenRGB Windows 64-bit\OpenRGB.exe') 'OpenRGB.exe'
}

$taskName = 'Desktop Ambient RAM'
$user = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
function Get-RamTask {
    $task = Get-ScheduledTask -TaskPath '\' -TaskName $taskName
    $owner = if ($task.Principal.UserId -match '^S-1-') { $task.Principal.UserId } else {
        ([Security.Principal.NTAccount]$task.Principal.UserId).Translate([Security.Principal.SecurityIdentifier]).Value
    }
    $actions = @($task.Actions | Where-Object { $_ })
    if ($owner -ne $user -or $task.Principal.LogonType -ne 'Interactive' -or $task.Principal.RunLevel -ne 'Highest' -or
        $actions.Count -ne 1 -or $actions[0].Execute -ine $ambient -or $actions[0].Arguments -cne '--startup' -or
        @($task.Triggers | Where-Object { $_ }).Count -ne 0 -or $task.Settings.Priority -notin 3, 7) {
        throw 'The existing RAM task does not match the supported on-demand task. It was not modified.'
    }
    $task
}

function Read-Processes {
    $console = @(Get-CimInstance Win32_Process -Filter "SessionId=$SessionId")
    $found = @{}
    foreach ($name in $expected.Keys) {
        $candidates = @($console | Where-Object { $_.Name -ieq $name -and $_.ExecutablePath -ieq $expected[$name] })
        if ($candidates.Count -gt 1) { throw "Multiple $name instances in the selected session." }
        if ($candidates.Count -eq 1) {
            $row = $candidates[0]
            $owner = Invoke-CimMethod -InputObject $row -MethodName GetOwnerSid -WhatIf:$false
            if ($owner.ReturnValue -ne 0 -or $owner.Sid -ne $user) { throw "$name is not owned by the desktop user." }
            $found[$name] = $row
        }
    }
    if ($found.ContainsKey('OpenRGB.exe') -and (!$found.ContainsKey('DesktopAmbient.exe') -or
        $found['OpenRGB.exe'].ParentProcessId -ne $found['DesktopAmbient.exe'].ProcessId -or
        $found['OpenRGB.exe'].CreationDate -lt $found['DesktopAmbient.exe'].CreationDate)) {
        throw 'OpenRGB is not a child of the current Desktop Ambilight process.'
    }
    foreach ($name in $expected.Keys) {
        if (!$found.ContainsKey($name)) { [pscustomobject]@{Name=$name; PID=$null; Priority='Not running'; Mark=$null}; continue }
        $row = $found[$name]
        $p = Get-Process -Id $row.ProcessId
        try {
            if ($p.SessionId -ne $SessionId -or $p.Path -ine $row.ExecutablePath -or
                [Math]::Abs(($p.StartTime - $row.CreationDate).TotalSeconds) -gt 1) { throw "$name changed during inspection." }
            [pscustomobject]@{Name=$name; PID=$p.Id; Priority=[string]$p.PriorityClass; Mark=$p.StartTime.ToFileTimeUtc()}
        } finally { $p.Dispose() }
    }
}

$task = Get-RamTask
$before = @(Read-Processes)
if ($Mode -ne 'Check') {
    $next = if ($Mode -eq 'RestoreTaskPriority') { 7 } else { 3 }
    if ($task.Settings.Priority -ne $next -and $PSCmdlet.ShouldProcess($taskName, "Set Task Scheduler priority to $next")) {
        $snapshot = [xml](Export-ScheduledTask -TaskPath '\' -TaskName $taskName)
        $task = Get-RamTask
        $priorityNode = $snapshot.Task.Settings.SelectSingleNode("*[local-name()='Priority']")
        $original = if ($priorityNode) { [int]$priorityNode.InnerText } else { 7 }
        if ($original -ne $task.Settings.Priority) { throw 'The task changed before update.' }
        $task.Settings.Priority = $next
        Set-ScheduledTask -TaskPath '\' -TaskName $taskName -Settings $task.Settings | Out-Null
        $after = [xml](Export-ScheduledTask -TaskPath '\' -TaskName $taskName)
        foreach ($xml in $snapshot, $after) {
            $node = $xml.Task.Settings.SelectSingleNode("*[local-name()='Priority']")
            if ($node) { [void]$node.ParentNode.RemoveChild($node) }
        }
        if ((Get-RamTask).Settings.Priority -ne $next -or $snapshot.DocumentElement.OuterXml -cne $after.DocumentElement.OuterXml) {
            throw 'The RAM task priority did not read back cleanly. Inspect before retrying.'
        }
    }
}
if ($Mode -eq 'Apply') {
    foreach ($row in $before | Where-Object { $_.Priority -in 'Idle', 'BelowNormal', 'Normal' }) {
        if (!$PSCmdlet.ShouldProcess("$($row.Name) PID $($row.PID)", 'Set process CPU priority AboveNormal')) { continue }
        $p = Get-Process -Id $row.PID
        try {
            if ($p.SessionId -ne $SessionId -or $p.Path -ine $expected[$row.Name] -or
                $p.StartTime.ToFileTimeUtc() -ne $row.Mark -or [string]$p.PriorityClass -ne $row.Priority) {
                throw "$($row.Name) changed during apply. No priority written for that process."
            }
            $p.PriorityClass = [Diagnostics.ProcessPriorityClass]::AboveNormal
            $p.Refresh()
            if ($p.PriorityClass -ne 'AboveNormal') { throw "Could not verify priority for $($row.Name)." }
        } finally { $p.Dispose() }
    }
}
[pscustomobject]@{
    RamTaskPriority = (Get-RamTask).Settings.Priority
    Processes = @(Read-Processes | Select-Object Name, PID, Priority)
}
