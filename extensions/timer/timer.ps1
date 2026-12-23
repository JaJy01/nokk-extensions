$ErrorActionPreference = "Stop"

$query = "$env:NOKK_LAUNCHER_QUERY".Trim()
$seconds = 0
if ($query -match '(?i)(\d+)\s*(s|sec|secondi|m|min|minuti|h|ore)?') {
    $amount = [int]$Matches[1]
    $unit = if ($Matches[2]) { $Matches[2].ToLower() } else { "m" }
    switch -Regex ($unit) {
        '^(s|sec|secondi)$' { $seconds = $amount }
        '^(h|ore)$' { $seconds = $amount * 3600 }
        default { $seconds = $amount * 60 }
    }
}

if ($seconds -le 0 -or $seconds -gt 86400) {
    Write-Output "Durata non valida. Scrivi per esempio: timer 5 (minuti) oppure timer 30s."
    exit 0
}

if ($seconds -ge 3600 -and ($seconds % 3600) -eq 0) {
    $label = "$([int]($seconds / 3600)) ore"
} elseif ($seconds -ge 60 -and ($seconds % 60) -eq 0) {
    $label = "$([int]($seconds / 60)) minuti"
} else {
    $label = "$seconds secondi"
}

$message = "Tempo scaduto: $label"
$child = @"
Add-Type -AssemblyName System.Windows.Forms
Start-Sleep -Seconds $seconds
[System.Windows.Forms.MessageBox]::Show('$message', 'NOKK Timer', 'OK', 'Information') | Out-Null
"@
$encoded = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($child))
Start-Process -FilePath "powershell" -WindowStyle Hidden -ArgumentList @("-NoProfile", "-EncodedCommand", $encoded)

Write-Output "Timer avviato: $label. Riceverai un avviso alla scadenza."
