[CmdletBinding()]
param(
    [Parameter(Mandatory)][ValidatePattern('^[A-Za-z0-9-]+$')][string]$Run,
    [Parameter(Mandatory)][string]$OutputDirectory,
    [ValidateRange(5,600)][int]$Samples = 120
)
$ErrorActionPreference = 'Stop'
Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public static class IdleCounters {
    [StructLayout(LayoutKind.Sequential)] private struct Ft {
        public uint lo, hi;
        public ulong Count { get { return ((ulong)hi << 32) | lo; } }
    }
    [StructLayout(LayoutKind.Sequential)] private struct Mem {
        public uint length, load;
        public ulong total, available, pageTotal, pageAvailable, virtTotal, virtAvailable, extended;
    }
    [DllImport("kernel32.dll")] private static extern bool GetSystemTimes(out Ft idle, out Ft kernel, out Ft user);
    [DllImport("kernel32.dll")] private static extern bool GlobalMemoryStatusEx(ref Mem memory);
    public static ulong[] Read() {
        Ft idle, kernel, user;
        var memory = new Mem { length = (uint)Marshal.SizeOf(typeof(Mem)) };
        if (!GetSystemTimes(out idle, out kernel, out user) || !GlobalMemoryStatusEx(ref memory)) {
            throw new InvalidOperationException("Could not read system counters.");
        }
        return new [] { idle.Count, kernel.Count + user.Count, (memory.total - memory.available) / 1048576 };
    }
}
'@
$null = New-Item -ItemType Directory -Path $OutputDirectory -Force
$csv = Join-Path $OutputDirectory "$Run.csv"
$json = Join-Path $OutputDirectory "$Run.json"
if ((Test-Path -LiteralPath $csv) -or (Test-Path -LiteralPath $json)) { throw "Run '$Run' already exists." }

function Read-Number([string]$Text) {
    $value = 0.0
    if ([double]::TryParse($Text.Trim(), [Globalization.NumberStyles]::Float, [Globalization.CultureInfo]::InvariantCulture, [ref]$value)) {
        $value
    }
}

function Summarize([object[]]$Values) {
    $items = @($Values | Where-Object { $null -ne $_ } | Sort-Object)
    if ($items.Count -eq 0) { return $null }
    $middle = [int][math]::Floor($items.Count / 2)
    $median = if ($items.Count % 2) { $items[$middle] } else { ($items[$middle - 1] + $items[$middle]) / 2 }
    [ordered]@{ Median = [math]::Round($median, 2); Min = $items[0]; Max = $items[-1] }
}

$gpu = [Diagnostics.Process]::new()
$gpu.StartInfo.FileName = (Get-Command nvidia-smi.exe -ErrorAction Stop).Source
$gpu.StartInfo.Arguments = '--query-gpu=power.draw,utilization.gpu,temperature.gpu --format=csv,noheader,nounits --loop=1'
$gpu.StartInfo.UseShellExecute = $false
$gpu.StartInfo.CreateNoWindow = $true
$gpu.StartInfo.RedirectStandardOutput = $true
$rows = [Collections.Generic.List[object]]::new()
$clock = [Diagnostics.Stopwatch]::StartNew()
$started = $false
try {
    $started = $gpu.Start()
    if (-not $started) { throw 'Unable to start NVIDIA telemetry.' }
    $previous = $null
    while ($rows.Count -lt $Samples) {
        $read = $gpu.StandardOutput.ReadLineAsync()
        if (-not $read.Wait(3500) -or $null -eq $read.Result) { throw 'NVIDIA telemetry stopped.' }
        $fields = $read.Result -split ','
        if ($fields.Count -ne 3) { continue }
        $current = [IdleCounters]::Read()
        if ($previous) {
            $total = $current[1] - $previous[1]
            if ($total -gt 0) {
                $rows.Add([pscustomobject]@{
                    TimeUtc = [DateTime]::UtcNow.ToString('o')
                    ElapsedSec = [math]::Round($clock.Elapsed.TotalSeconds, 2)
                    GpuBoardWatts = (Read-Number $fields[0])
                    GpuUtilPercent = (Read-Number $fields[1])
                    GpuTempC = (Read-Number $fields[2])
                    SystemCpuPercent = [math]::Round((1 - (($current[0] - $previous[0]) / $total)) * 100, 2)
                    SystemUsedRamMiB = $current[2]
                })
            }
        }
        $previous = $current
    }
} finally {
    if ($started -and -not $gpu.HasExited) { $gpu.Kill(); $gpu.WaitForExit() }
    $gpu.Dispose()
    if ($rows.Count) { $rows | Export-Csv -LiteralPath $csv -NoTypeInformation }
}

$summary = [ordered]@{
    Run = $Run
    Samples = $rows.Count
    ElapsedSec = [Math]::Round($clock.Elapsed.TotalSeconds, 1)
    GpuBoardWatts = (Summarize $rows.GpuBoardWatts)
    GpuUtilPercent = (Summarize $rows.GpuUtilPercent)
    SystemCpuPercent = (Summarize $rows.SystemCpuPercent)
    SystemUsedRamMiB = (Summarize $rows.SystemUsedRamMiB)
}
$summary | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath $json -Encoding utf8
Get-Content -LiteralPath $json -Raw
