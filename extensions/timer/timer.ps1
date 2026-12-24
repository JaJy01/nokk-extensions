$ErrorActionPreference = "Stop"

$query = "$env:NOKK_LAUNCHER_QUERY".Trim()
$folder = Join-Path $env:APPDATA "NOKK\timers"

function Get-Label([int]$total) {
    if ($total -ge 3600 -and ($total % 3600) -eq 0) {
        return "$([int]($total / 3600)) ore"
    }
    if ($total -ge 60 -and ($total % 60) -eq 0) {
        return "$([int]($total / 60)) minuti"
    }
    return "$total secondi"
}

function Format-Remaining([int]$total) {
    $total = [Math]::Max(0, $total)
    $h = [int][Math]::Floor($total / 3600)
    $m = [int][Math]::Floor(($total % 3600) / 60)
    $s = $total % 60
    if ($h -gt 0) { return "${h} h ${m} min" }
    if ($m -gt 0) { return "${m} min ${s} s" }
    return "${s} s"
}

function Get-ActiveTimers {
    $active = @()
    if (-not (Test-Path -LiteralPath $folder)) { return $active }
    $now = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
    $files = @(Get-ChildItem -LiteralPath $folder -Filter "*.json" -File -ErrorAction SilentlyContinue)
    foreach ($f in $files) {
        try {
            $data = Get-Content -LiteralPath $f.FullName -Raw -Encoding UTF8 | ConvertFrom-Json
            $ends = [long]$data.ends
            if ($ends -le $now) {
                Remove-Item -LiteralPath $f.FullName -Force -ErrorAction SilentlyContinue
                continue
            }
            $active += @{
                Name      = "$($data.name)"
                Seconds   = [int]$data.seconds
                Label     = Get-Label ([int]$data.seconds)
                Remaining = Format-Remaining ([int]($ends - $now))
                Ends      = $ends
            }
        } catch {
            Remove-Item -LiteralPath $f.FullName -Force -ErrorAction SilentlyContinue
        }
    }
    return @($active | Sort-Object { $_.Ends })
}

$seconds = 0
$name = ""
$match = [regex]::Match($query, '(?i)(\d+)\s*(secondi|secondo|sec|s|minuti|minuto|min|ore|ora|h|m)?(?![a-z])\s*(.*)$')
if ($match.Success) {
    $amount = [int]$match.Groups[1].Value
    $unit = if ($match.Groups[2].Success) { $match.Groups[2].Value.ToLowerInvariant() } else { "m" }
    $name = $match.Groups[3].Value
    switch -Regex ($unit) {
        '^(s|sec|secondo|secondi)$' { $seconds = $amount }
        '^(h|ora|ore)$' { $seconds = $amount * 3600 }
        default { $seconds = $amount * 60 }
    }
}

$name = ($name -replace '\s+', ' ').Trim()
if ($name -eq "") { $name = "Timer" }
if ($name.Length -gt 40) { $name = $name.Substring(0, 40).Trim() }

if ($seconds -le 0 -or $seconds -gt 86400) {
    Write-Output "Durata non valida. Scrivi per esempio: timer 5 (minuti), timer 30s oppure timer 10 pasta."
    exit 0
}

if (-not (Test-Path -LiteralPath $folder)) {
    New-Item -ItemType Directory -Path $folder -Force | Out-Null
}

# Pulizia dei timer scaduti
$null = Get-ActiveTimers

$label = Get-Label $seconds
$id = [Guid]::NewGuid().ToString("N")
$stateFile = Join-Path $folder "$id.json"
$ends = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds() + $seconds
@{ name = $name; seconds = $seconds; ends = $ends; label = $label } |
    ConvertTo-Json -Compress | Set-Content -LiteralPath $stateFile -Encoding UTF8

$message = "Tempo scaduto: $name ($label)"
$msgEsc = $message.Replace("'", "''")
$stateEsc = $stateFile.Replace("'", "''")
$child = @"
Add-Type -AssemblyName System.Windows.Forms
Start-Sleep -Seconds $seconds
try {
    [System.Windows.Forms.MessageBox]::Show('$msgEsc', 'NOKK Timer', 'OK', 'Information') | Out-Null
} finally {
    Remove-Item -LiteralPath '$stateEsc' -Force -ErrorAction SilentlyContinue
}
"@
$encoded = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($child))
$startParams = @{ FilePath = "powershell"; ArgumentList = @("-NoProfile", "-EncodedCommand", $encoded) }
if ($PSVersionTable.PSEdition -eq "Desktop" -or $IsWindows) { $startParams["WindowStyle"] = "Hidden" }
Start-Process @startParams

Write-Output "Timer avviato: $name - $label. Riceverai un avviso alla scadenza."

$active = @(Get-ActiveTimers)
if ($active.Count -gt 0) {
    Write-Output "Timer attivi:"
    foreach ($t in $active) {
        Write-Output "- $($t.Name): $($t.Label) (mancano $($t.Remaining))"
    }
}
