#Requires -Version 7.5
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string] $LampExe,
    [Parameter(Mandatory)][ValidatePattern('^[0-9a-fA-F]{64}$')][string] $ExpectedSha256
)
$ErrorActionPreference = 'Stop'
if (!$IsWindows) { throw 'Corner Lamp Startup shortcuts require Windows.' }
$item = Get-Item -LiteralPath $LampExe
if ($item -isnot [IO.FileInfo] -or $item.Name -ine 'corner-lamp.exe' -or
    ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
    throw 'Select the installed corner-lamp.exe, not a directory or link.'
}
$exe = $item.FullName
if ((Get-FileHash -LiteralPath $exe -Algorithm SHA256).Hash -ine $ExpectedSha256) {
    throw 'Corner Lamp does not match the expected build digest.'
}
$directory = $item.DirectoryName
$startup = [Environment]::GetFolderPath('Startup')
if (!$startup -or !(Test-Path -LiteralPath $startup -PathType Container)) {
    throw 'No per-user Startup folder.'
}
$link = Join-Path $startup 'Corner Lamp.lnk'
$shell = New-Object -ComObject WScript.Shell
if (!(Test-Path -LiteralPath $link)) {
    $temp = Join-Path ([IO.Path]::GetTempPath()) ('Corner-Lamp-' + [guid]::NewGuid().ToString('N') + '.lnk')
    try {
        $shortcut = $shell.CreateShortcut($temp)
        $shortcut.TargetPath = $exe
        $shortcut.WorkingDirectory = $directory
        $shortcut.Arguments = ''
        $shortcut.Description = 'Open Corner Lamp on its saved display after signing in'
        $shortcut.Save()
        [IO.File]::Copy($temp, $link, $false)
    } finally {
        if ([IO.File]::Exists($temp)) { [IO.File]::Delete($temp) }
    }
}
$linkItem = Get-Item -LiteralPath $link
if ($linkItem -isnot [IO.FileInfo] -or ($linkItem.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
    throw 'The existing Startup entry is not an ordinary shortcut. It was not changed.'
}
$actual = $shell.CreateShortcut($link)
if ($actual.TargetPath -ine $exe -or $actual.WorkingDirectory -ine $directory -or $actual.Arguments -ne '') {
    throw 'The existing Startup shortcut has different settings. It was not overwritten.'
}
'VERIFIED_STARTUP_SHORTCUT'
