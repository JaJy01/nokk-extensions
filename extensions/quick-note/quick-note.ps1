$ErrorActionPreference = "Stop"

$folder = Join-Path $env:APPDATA "NOKK"
$file = Join-Path $folder "notes.txt"
$command = "$env:NOKK_EXTENSION_COMMAND".Trim().ToLower()
$query = "$env:NOKK_LAUNCHER_QUERY".Trim()

if ($command -eq "open") {
    if (-not (Test-Path -LiteralPath $file)) {
        Write-Output "Nessuna nota salvata. Scrivi per esempio: nota comprare il pane"
        exit 0
    }
    @{ title = "Apri le note"; subtitle = $file; icon = "NT"; action = @{ open = $file } } |
        ConvertTo-Json -Compress -Depth 4
    exit 0
}

if ($command -eq "add") {
    $text = $query -replace '^\S+\s+', ''
    $text = $text.Trim()
    if ([string]::IsNullOrWhiteSpace($text)) {
        Write-Output "Scrivi il testo della nota, per esempio: nota comprare il pane"
        exit 0
    }
    if (-not (Test-Path -LiteralPath $folder)) {
        New-Item -ItemType Directory -Path $folder -Force | Out-Null
    }
    $line = "$(Get-Date -Format 'yyyy-MM-dd HH:mm') | $($text -replace '\s+', ' ')"
    Add-Content -LiteralPath $file -Value $line -Encoding UTF8
    Write-Output "Nota salvata."
    exit 0
}

if (-not (Test-Path -LiteralPath $file)) {
    Write-Output "Nessuna nota salvata. Scrivi per esempio: nota comprare il pane"
    exit 0
}

$lines = @(Get-Content -LiteralPath $file -Encoding UTF8 | Where-Object { $_.Trim() -ne "" } | Select-Object -Last 20)
if ($lines.Count -eq 0) {
    Write-Output "Nessuna nota salvata."
    exit 0
}
[array]::Reverse($lines)
foreach ($line in $lines) {
    $parts = $line -split '\s*\|\s*', 2
    $when = $parts[0]
    $text = if ($parts.Count -gt 1) { $parts[1] } else { $line }
    @{ title = $text; subtitle = $when; icon = "NT"; action = @{ copy = $text } } |
        ConvertTo-Json -Compress -Depth 4
}
