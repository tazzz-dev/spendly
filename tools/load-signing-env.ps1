# Memuat variabel signing Spendly dari file .env ke proses PowerShell saat ini.
#
# Contoh:
#   ./tools/load-signing-env.ps1 -Path "$HOME\.spendly\spendly-signing\spendly-signing.env"
#   flutter build apk --release
#
# Script ini hanya mengubah environment proses; tidak menulis apa pun ke disk.

[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$Path
)

if (-not (Test-Path -LiteralPath $Path)) {
    Write-Error "File env tidak ditemukan: $Path"
    exit 1
}

$loaded = 0
Get-Content -LiteralPath $Path | ForEach-Object {
    $line = $_.Trim()
    if ($line -eq '' -or $line.StartsWith('#')) { return }
    if ($line -notmatch '^([A-Za-z_][A-Za-z0-9_]*)\s*=\s*(.*)$') { return }

    $name = $Matches[1]
    $value = $Matches[2].Trim()
    if ($value.Length -ge 2 -and (
            ($value.StartsWith('"') -and $value.EndsWith('"')) -or
            ($value.StartsWith("'") -and $value.EndsWith("'")))) {
        $value = $value.Substring(1, $value.Length - 2)
    }

    [Environment]::SetEnvironmentVariable($name, $value, 'Process')
    $script:loaded++
    Write-Verbose "Dimuat: $name"
}

Write-Host "Selesai memuat $loaded variabel signing ke proses ini." -ForegroundColor Green
