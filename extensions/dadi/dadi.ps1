$ErrorActionPreference = "Stop"

$command = "$env:NOKK_EXTENSION_COMMAND".Trim().ToLowerInvariant()
$query = "$env:NOKK_LAUNCHER_QUERY".Trim()

$script:rng = [Security.Cryptography.RandomNumberGenerator]::Create()

function Get-RandomInt([int]$max) {
    if ($max -le 0) { throw "Limite non valido." }
    $bytes = New-Object byte[] 4
    $limit = [uint32]::MaxValue - ([uint32]::MaxValue % [uint32]$max)
    while ($true) {
        $script:rng.GetBytes($bytes)
        $value = [BitConverter]::ToUInt32($bytes, 0)
        if ($value -lt $limit) {
            return [int]($value % [uint32]$max)
        }
    }
}

function Remove-Prefix([string]$text, [string[]]$words) {
    $result = $text.Trim()
    foreach ($w in $words) {
        $result = $result -replace ('(?i)^' + [regex]::Escape($w) + '\b\s*'), ''
    }
    return $result.Trim()
}

try {
    switch ($command) {
        "moneta" {
            $face = if ((Get-RandomInt 2) -eq 0) { "Testa" } else { "Croce" }
            Write-Output "Moneta: $face"
        }
        "scegli" {
            $text = Remove-Prefix $query @("scegli", "sorteggia", "scegliere", "sorteggio", "tra", "fra")
            $options = @()
            if ($text -match ',') {
                $options = @($text -split ',' | ForEach-Object { $_.Trim() } | Where-Object { $_ -ne "" })
            } else {
                $options = @($text -split '(?i)\s+(?:oppure|o)\s+' | ForEach-Object { $_.Trim() } | Where-Object { $_ -ne "" })
            }
            if ($options.Count -lt 2) {
                Write-Output "Scrivi almeno due opzioni, per esempio: scegli tra pizza, pasta, sushi"
                break
            }
            $pick = $options[(Get-RandomInt $options.Count)]
            Write-Output "Scelta: $pick"
            Write-Output "Tra: $($options -join ', ')"
        }
        default {
            # Comando "dado" (anche per comandi non riconosciuti)
            $text = Remove-Prefix $query @("dado", "dadi", "tira", "lancia", "lancio", "tirare")
            $text = ($text -replace '\s+', '')
            $count = 1
            $sides = 6
            $valid = $false

            if ($text -eq "") {
                $valid = $true
            } elseif ($text -match '^(\d*)d(\d+)$') {
                $count = if ($Matches[1] -eq "") { 1 } else { [int]$Matches[1] }
                $sides = [int]$Matches[2]
                $valid = $true
            } elseif ($text -match '^(\d+)$') {
                $sides = [int]$Matches[1]
                $valid = $true
            }

            if (-not $valid) {
                Write-Output "Formato non valido. Scrivi per esempio: dado, 2d6, d20, dado 20."
                break
            }
            if ($count -lt 1 -or $count -gt 20) {
                Write-Output "Numero di dadi non valido: usa da 1 a 20 dadi."
                break
            }
            if ($sides -lt 2 -or $sides -gt 1000) {
                Write-Output "Numero di facce non valido: usa da 2 a 1000."
                break
            }

            $rolls = @()
            $total = 0
            for ($i = 0; $i -lt $count; $i++) {
                $roll = (Get-RandomInt $sides) + 1
                $rolls += $roll
                $total += $roll
            }

            if ($rolls.Count -eq 1) {
                Write-Output "d${sides}: $($rolls[0])"
            } else {
                Write-Output "${count}d${sides}: $total ($($rolls -join ' + '))"
            }
        }
    }
} catch {
    Write-Output "Errore nel sorteggio: $($_.Exception.Message)"
} finally {
    if ($null -ne $script:rng) { $script:rng.Dispose() }
}
