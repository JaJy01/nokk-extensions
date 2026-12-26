$ErrorActionPreference = "Stop"

$command = "$env:NOKK_EXTENSION_COMMAND".Trim().ToLowerInvariant()
$query = "$env:NOKK_LAUNCHER_QUERY".Trim()

$folder = Join-Path $env:APPDATA "NOKK"
$file = Join-Path $folder "cronometro.json"

function Format-Time([double]$seconds) {
    if ($seconds -lt 0) { $seconds = 0 }
    $total = [int][Math]::Floor($seconds)
    $h = [int][Math]::Floor($total / 3600)
    $m = [int][Math]::Floor(($total % 3600) / 60)
    $s = $total % 60
    $ms = [int][Math]::Floor(($seconds - $total) * 1000)
    if ($h -gt 0) { return "{0:D2}:{1:D2}:{2:D2}.{3:D3}" -f $h, $m, $s, $ms }
    return "{0:D2}:{1:D2}.{2:D3}" -f $m, $s, $ms
}

function Load-State {
    if (-not (Test-Path -LiteralPath $file)) {
        return @{ Running = $false; Start = 0.0; Base = 0.0; Laps = @() }
    }
    try {
        $data = Get-Content -LiteralPath $file -Raw -Encoding UTF8 | ConvertFrom-Json
        $laps = @()
        if ($null -ne $data.laps) { $laps = @($data.laps) }
        return @{ Running = [bool]$data.running; Start = [double]$data.start; Base = [double]$data.base; Laps = $laps }
    } catch {
        return @{ Running = $false; Start = 0.0; Base = 0.0; Laps = @() }
    }
}

function Save-State($state) {
    if (-not (Test-Path -LiteralPath $folder)) {
        New-Item -ItemType Directory -Path $folder -Force | Out-Null
    }
    @{ running = $state.Running; start = $state.Start; base = $state.Base; laps = @($state.Laps) } |
        ConvertTo-Json -Compress -Depth 4 | Set-Content -LiteralPath $file -Encoding UTF8
}

function NowSeconds { return [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds() / 1000.0 }

try {
    $state = Load-State

    switch ($command) {
        "avvia" {
            if ($state.Running) {
                Write-Output "Cronometro gia in esecuzione."
                exit 0
            }
            $state.Start = (NowSeconds)
            $state.Running = $true
            if ($state.Base -le 0) { $state.Base = 0.0; $state.Laps = @() }
            Save-State $state
            Write-Output "Cronometro avviato."
        }
        "ferma" {
            if (-not $state.Running) {
                if ($state.Base -gt 0) {
                    Write-Output "Cronometro fermato: $(Format-Time $state.Base)"
                } else {
                    Write-Output "Cronometro non in esecuzione."
                }
                exit 0
            }
            $elapsed = $state.Base + ((NowSeconds) - $state.Start)
            $state.Base = $elapsed
            $state.Running = $false
            $state.Start = 0.0
            Save-State $state
            Write-Output "Cronometro fermato: $(Format-Time $elapsed)"
        }
        "azzera" {
            $state = @{ Running = $false; Start = 0.0; Base = 0.0; Laps = @() }
            if (Test-Path -LiteralPath $file) { Remove-Item -LiteralPath $file -Force -ErrorAction SilentlyContinue }
            Write-Output "Cronometro azzerato."
        }
        "giri" {
            if (-not $state.Running) {
                if ($state.Laps.Count -gt 0) {
                    $i = 1
                    foreach ($lap in $state.Laps) {
                        Write-Output "Giro ${i}: $(Format-Time $lap)"
                        $i++
                    }
                    exit 0
                }
                Write-Output "Cronometro non in esecuzione."
                exit 0
            }
            $elapsed = $state.Base + ((NowSeconds) - $state.Start)
            $state.Laps = @($state.Laps) + $elapsed
            Save-State $state
            $n = $state.Laps.Count
            Write-Output "Giro ${n}: $(Format-Time $elapsed)"
        }
        "stato" {
            if ($state.Running) {
                $elapsed = $state.Base + ((NowSeconds) - $state.Start)
                Write-Output "Cronometro in esecuzione: $(Format-Time $elapsed)"
            } elseif ($state.Base -gt 0) {
                Write-Output "Cronometro fermato: $(Format-Time $state.Base)"
            } else {
                Write-Output "Cronometro azzerato."
            }
            if ($state.Laps.Count -gt 0) {
                $i = 1
                foreach ($lap in $state.Laps) {
                    Write-Output "Giro ${i}: $(Format-Time $lap)"
                    $i++
                }
            }
        }
        default {
            if ($state.Running) {
                $elapsed = $state.Base + ((NowSeconds) - $state.Start)
                Write-Output "Cronometro in esecuzione: $(Format-Time $elapsed)"
            } elseif ($state.Base -gt 0) {
                Write-Output "Cronometro fermato: $(Format-Time $state.Base)"
            } else {
                Write-Output "Cronometro pronto. Comandi: avvia, ferma, azzera, giri."
            }
        }
    }
} catch {
    Write-Output "Errore nel cronometro: $($_.Exception.Message)"
}
