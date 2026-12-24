$ErrorActionPreference = "Stop"

$folder = Join-Path $env:APPDATA "NOKK"
$file = Join-Path $folder "appunti.txt"
$command = "$env:NOKK_EXTENSION_COMMAND".Trim().ToLowerInvariant()
$query = "$env:NOKK_LAUNCHER_QUERY".Trim()

function Remove-Prefix([string]$text, [string[]]$words) {
    $result = $text.Trim()
    foreach ($w in $words) {
        $result = $result -replace ('(?i)^' + [regex]::Escape($w) + '\b\s*'), ''
    }
    return $result.Trim()
}

function Get-Entries {
    $result = @()
    if (-not (Test-Path -LiteralPath $file)) { return $result }
    $lines = @(Get-Content -LiteralPath $file -Encoding UTF8 | Where-Object { $_.Trim() -ne "" })
    foreach ($line in $lines) {
        $parts = $line -split '\s*\|\s*', 2
        $when = $parts[0]
        $text = if ($parts.Count -gt 1) { $parts[1] } else { $line }
        $result += @{ When = $when; Text = $text }
    }
    return $result
}

function Write-Card([string]$title, [string]$subtitle) {
    @{ title = $title; subtitle = $subtitle; icon = "AP"; action = @{ copy = $title } } |
        ConvertTo-Json -Compress -Depth 4
}

try {
    switch ($command) {
        "salva" {
            $text = Remove-Prefix $query @("appunti", "salva", "salvare")
            if ([string]::IsNullOrWhiteSpace($text)) {
                Write-Output "Scrivi il testo dell'appunto, per esempio: appunti salva chiamare Marco"
                exit 0
            }
            if (-not (Test-Path -LiteralPath $folder)) {
                New-Item -ItemType Directory -Path $folder -Force | Out-Null
            }
            $line = "$(Get-Date -Format 'yyyy-MM-dd HH:mm') | $($text -replace '\s+', ' ')"
            Add-Content -LiteralPath $file -Value $line -Encoding UTF8
            Write-Output "Appunto salvato."
        }
        "elenca" {
            $entries = @(Get-Entries)
            $entries = @($entries | Select-Object -Last 20)
            if ($entries.Count -eq 0) {
                Write-Output "Nessun appunto salvato. Scrivi per esempio: appunti salva chiamare Marco"
                exit 0
            }
            [array]::Reverse($entries)
            foreach ($entry in $entries) {
                Write-Card $entry.Text $entry.When
            }
        }
        "copia" {
            $text = Remove-Prefix $query @("appunti", "copia", "copiare")
            if (-not [string]::IsNullOrWhiteSpace($text)) {
                Write-Card $text "Copia negli appunti"
                exit 0
            }
            $entries = @(Get-Entries)
            if ($entries.Count -eq 0) {
                Write-Output "Nessun appunto salvato. Scrivi per esempio: appunti salva chiamare Marco"
                exit 0
            }
            $last = $entries[$entries.Count - 1]
            Write-Card $last.Text "Copia negli appunti ($($last.When))"
        }
        default {
            Write-Output "Appunti rapidi"
            Write-Output 'Salva: "appunti salva chiamare Marco". Elenca: "appunti elenca". Copia l ultimo: "appunti copia".'
            Write-Output 'Per copiare un testo preciso: "appunti copia testo da copiare".'
        }
    }
} catch {
    Write-Output "Errore negli appunti: $($_.Exception.Message)"
}
