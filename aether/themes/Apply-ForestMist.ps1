[CmdletBinding(SupportsShouldProcess)]
param(
    [ValidateSet('Check', 'Apply')][string]$Mode = 'Check',
    [string]$StateRoot = $(if ($env:XDG_STATE_HOME) { $env:XDG_STATE_HOME } else { Join-Path $HOME '.local/state' })
)

$ErrorActionPreference = 'Stop'
$source = Join-Path $PSScriptRoot 'forest-mist-dark.json'
$directory = Join-Path $StateRoot 'caelestia'
$target = Join-Path $directory 'scheme.json'
$scheme = Get-Content -Raw -LiteralPath $source | ConvertFrom-Json
if ($scheme.name -cne 'forest-mist' -or $scheme.mode -cne 'dark' -or
    !$scheme.colours.primary -or !$scheme.colours.surface -or !$scheme.colours.onSurface -or
    @($scheme.colours.PSObject.Properties | Where-Object { $_.Value -cnotmatch '^[0-9a-f]{6}$' }).Count) {
    throw 'Forest Mist does not match the Aether scheme format.'
}

function Get-Sha($Path) { (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash }
function Assert-NotLink($Path) {
    if ((Get-Item -LiteralPath $Path -Force).Attributes -band [IO.FileAttributes]::ReparsePoint) {
        throw "Refusing to replace a linked scheme path: $Path"
    }
}

$expected = Get-Sha $source
$before = $null
$backup = $null
if (Test-Path -LiteralPath $directory) { Assert-NotLink $directory }
if (Test-Path -LiteralPath $target) {
    Assert-NotLink $target
    $before = Get-Sha $target
}
if ($Mode -eq 'Apply' -and $before -ne $expected -and $PSCmdlet.ShouldProcess($target, 'Install Forest Mist dark palette')) {
    [IO.Directory]::CreateDirectory($directory) | Out-Null
    Assert-NotLink $directory
    $tag = [Guid]::NewGuid().ToString('N')
    $staged = Join-Path $directory ('.scheme-' + $tag + '.tmp')
    try {
        [IO.File]::Copy($source, $staged, $false)
        if ((Get-Sha $staged) -ne $expected) { throw 'Staged palette differs from the source.' }
        if ($null -ne $before) {
            Assert-NotLink $target
            if ((Get-Sha $target) -ne $before) { throw 'The existing scheme changed during staging.' }
            $backup = Join-Path $directory ('scheme-before-forest-mist-' + $tag + '.json.bak')
            [IO.File]::Replace($staged, $target, $backup)
            if ((Get-Sha $backup) -ne $before) { throw 'Rollback copy differs from the existing scheme.' }
        } else {
            [IO.File]::Move($staged, $target)
        }
        if ((Get-Sha $target) -ne $expected) { throw 'Installed palette differs from the source.' }
    } finally {
        if (Test-Path -LiteralPath $staged -PathType Leaf) { Remove-Item -LiteralPath $staged -Force }
    }
}
$installed = if (Test-Path -LiteralPath $target -PathType Leaf) { (Get-Sha $target) -eq $expected } else { $false }
[ordered]@{ path = $target; installed = $installed; sha256 = $expected; previousSha256 = $before; backup = $backup } | ConvertTo-Json -Compress
