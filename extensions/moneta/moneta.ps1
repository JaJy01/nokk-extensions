$ErrorActionPreference = "Stop"

$command = "$env:NOKK_EXTENSION_COMMAND".Trim().ToLowerInvariant()
$query = "$env:NOKK_LAUNCHER_QUERY".Trim()

$folder = Join-Path $env:APPDATA "NOKK"
$file = Join-Path $folder "moneta.json"

function Load-State {
    if (-not (Test-Path -LiteralPath $file)) {
        return @{ Testa = 0; Croce = 0 }
    }
    try {
        $data = Get-Content -LiteralPath $file -Raw -Encoding UTF8 | ConvertFrom-Json
        return @{ Testa = [int]$data.testa; Croce = [int]$data.croce }
    } catch {
        return @{ Testa = 0; Croce = 0 }
    }
}

function Save-State([hashtable]$state) {
    if (-not (Test-Path -LiteralPath $folder)) {
        New-Item -ItemType Directory -Path $folder -Force | Out-Null
    }
    @{ testa = $state.Testa; croce = $state.Croce } | ConvertTo-Json -Compress | Set-Content -LiteralPath $file -Encoding UTF8
}

try {
    $state = Load-State

    switch ($command) {
        "statistiche" {
            $total = $state.Testa + $state.Croce
            Write-Output "Conteggio moneta:"
            Write-Output "Testa: $($state.Testa)"
            Write-Output "Croce: $($state.Croce)"
            Write-Output "Totale: $total"
        }
        "azzera" {
            Save-State @{ Testa = 0; Croce = 0 }
            Write-Output "Conteggio azzerato."
        }
        default {
            $rng = [Security.Cryptography.RandomNumberGenerator]::Create()
            try {
                $bytes = New-Object byte[] 4
                $rng.GetBytes($bytes)
                $value = [BitConverter]::ToUInt32($bytes, 0)
                $face = if (($value % 2) -eq 0) { "Testa" } else { "Croce" }
            } finally {
                $rng.Dispose()
            }
            if ($face -eq "Testa") { $state.Testa++ } else { $state.Croce++ }
            Save-State $state
            $total = $state.Testa + $state.Croce
            Write-Output "Moneta: $face"
            Write-Output "Conteggio: Testa $($state.Testa), Croce $($state.Croce) (totale $total)"
        }
    }
} catch {
    Write-Output "Errore nella moneta: $($_.Exception.Message)"
}
