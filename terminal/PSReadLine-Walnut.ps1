# Optional PowerShell 7 profile fragment. No installs, networking, key remaps,
# history-file changes, or writes. Apply only in an interactive terminal.
if (-not [Console]::IsInputRedirected -and -not [Console]::IsOutputRedirected) {
    Import-Module PSReadLine -ErrorAction Stop
    Set-PSReadLineOption -PredictionSource History -PredictionViewStyle InlineView -Colors @{
        InlinePrediction = '#A89A8B'
    }
}
