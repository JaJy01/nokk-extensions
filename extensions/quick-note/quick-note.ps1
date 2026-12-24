$ErrorActionPreference = "Stop"

$folder = Join-Path $env:APPDATA "NOKK"
$file = Join-Path $folder "notes.txt"
$command = "$env:NOKK_EXTENSION_COMMAND".Trim().ToLower()
$query = "$env:NOKK_LAUNCHER_QUERY".Trim()

function Remove-Prefix([string]$text, [string[]]$words) {
    $result = $text.Trim()
    foreach ($w in $words) {
        $result = $result -replace ('(?i)^' + [regex]::Escape($w) + '\b\s*'), ''
    }
    return $result.Trim()
}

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

if ($command -eq "search") {
    $term = Remove-Prefix $query @("nota", "note", "cerca", "cerca nelle note", "trova")
    if ([string]::IsNullOrWhiteSpace($term)) {
        Write-Output "Scrivi cosa cercare, per esempio: nota cerca pane"
        exit 0
    }
    if (-not (Test-Path -LiteralPath $file)) {
        Write-Output "Nessuna nota salvata. Scrivi per esempio: nota comprare il pane"
        exit 0
    }
    $lines = @(Get-Content -LiteralPath $file -Encoding UTF8 | Where-Object { $_.Trim() -ne "" })
    $found = @()
    foreach ($line in $lines) {
        $parts = $line -split '\s*\|\s*', 2
        $when = $parts[0]
        $text = if ($parts.Count -gt 1) { $parts[1] } else { $line }
        if ($text.IndexOf($term, [StringComparison]::OrdinalIgnoreCase) -ge 0) {
            $found += @{ When = $when; Text = $text }
        }
    }
    if ($found.Count -eq 0) {
        Write-Output "Nessuna nota trovata per: $term"
        exit 0
    }
    $found = @($found | Select-Object -Last 20)
    [array]::Reverse($found)
    foreach ($item in $found) {
        @{ title = $item.Text; subtitle = $item.When; icon = "NT"; action = @{ copy = $item.Text } } |
            ConvertTo-Json -Compress -Depth 4
    }
    exit 0
}

if ($command -eq "delete-last") {
    if (-not (Test-Path -LiteralPath $file)) {
        Write-Output "Nessuna nota salvata."
        exit 0
    }
    $lines = @(Get-Content -LiteralPath $file -Encoding UTF8)
    $index = -1
    for ($i = $lines.Count - 1; $i -ge 0; $i--) {
        if ($lines[$i].Trim() -ne "") { $index = $i; break }
    }
    if ($index -lt 0) {
        Write-Output "Nessuna nota salvata."
        exit 0
    }
    $removed = $lines[$index]
    $kept = @()
    for ($i = 0; $i -lt $lines.Count; $i++) {
        if ($i -ne $index) { $kept += $lines[$i] }
    }
    $kept = @($kept | Where-Object { $_.Trim() -ne "" })
    if ($kept.Count -eq 0) {
        Remove-Item -LiteralPath $file -Force
    } else {
        [IO.File]::WriteAllLines($file, [string[]]$kept)
    }
    $parts = $removed -split '\s*\|\s*', 2
    $text = if ($parts.Count -gt 1) { $parts[1] } else { $removed }
    Write-Output "Ultima nota eliminata: $text"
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
