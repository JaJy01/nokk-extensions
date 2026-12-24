$ErrorActionPreference = "Stop"

$command = "$env:NOKK_EXTENSION_COMMAND".Trim().ToLowerInvariant()
$query = "$env:NOKK_LAUNCHER_QUERY".Trim()
$inv = [Globalization.CultureInfo]::InvariantCulture

function Format-Result([double]$value) {
    if ([double]::IsNaN($value) -or [double]::IsInfinity($value)) {
        throw "Risultato non valido (numero troppo grande o divisione per zero)."
    }
    $rounded = [Math]::Round($value, 10)
    if ($rounded -eq 0) { $rounded = 0.0 }
    return $rounded.ToString("0.############", $inv)
}

function Show-Help {
    Write-Output "Calcolatrice"
    Write-Output 'Operatori: + - * / ^ ( ) e percentuale %.'
    Write-Output 'Esempi: "(120*4)/3", "12,5 + 7", "25% di 80", "80 - 15%", "radice di 2", "2^10".'
    Write-Output "Numeri con virgola o punto. Per la radice puoi scrivere radice di X oppure sqrt(X)."
}

function Get-Token {
    if ($script:calcPos -lt $script:calcTokens.Count) {
        return $script:calcTokens[$script:calcPos]
    }
    return $null
}

function Read-Token {
    $t = Get-Token
    if ($null -ne $t) { $script:calcPos++ }
    return $t
}

function Parse-Expr {
    $value = Parse-Term
    while ($true) {
        $t = Get-Token
        if ($null -ne $t -and $t.T -eq "op" -and ($t.V -eq "+" -or $t.V -eq "-")) {
            $null = Read-Token
            $right = Parse-Term
            if ($t.V -eq "+") { $value = $value + $right } else { $value = $value - $right }
        } else {
            break
        }
    }
    return $value
}

function Parse-Term {
    $value = Parse-Power
    while ($true) {
        $t = Get-Token
        if ($null -ne $t -and $t.T -eq "op" -and ($t.V -eq "*" -or $t.V -eq "/")) {
            $null = Read-Token
            $right = Parse-Power
            if ($t.V -eq "*") {
                $value = $value * $right
            } else {
                if ($right -eq 0) { throw "Divisione per zero." }
                $value = $value / $right
            }
        } else {
            break
        }
    }
    return $value
}

function Parse-Power {
    $value = Parse-Unary
    $t = Get-Token
    if ($null -ne $t -and $t.T -eq "op" -and $t.V -eq "^") {
        $null = Read-Token
        $right = Parse-Power
        $value = [Math]::Pow($value, $right)
    }
    return $value
}

function Parse-Unary {
    $t = Get-Token
    if ($null -ne $t -and $t.T -eq "op" -and ($t.V -eq "+" -or $t.V -eq "-")) {
        $null = Read-Token
        $value = Parse-Unary
        if ($t.V -eq "-") { return -$value }
        return $value
    }
    return Parse-Primary
}

function Parse-Primary {
    $t = Read-Token
    if ($null -eq $t) { throw "Espressione incompleta." }

    if ($t.T -eq "num") {
        $value = [double]$t.V
        $next = Get-Token
        if ($null -ne $next -and $next.T -eq "op" -and $next.V -eq "%") {
            $null = Read-Token
            $value = $value / 100.0
        }
        return $value
    }

    if ($t.T -eq "func") {
        $next = Get-Token
        if ($null -eq $next) { throw "Manca il valore dopo sqrt." }
        if ($next.T -eq "op" -and $next.V -eq "(") {
            $null = Read-Token
            $value = Parse-Expr
            $close = Read-Token
            if ($null -eq $close -or $close.T -ne "op" -or $close.V -ne ")") {
                throw "Manca una parentesi chiusa."
            }
        } else {
            $value = Parse-Unary
        }
        if ($value -lt 0) { throw "Radice di un numero negativo." }
        return [Math]::Sqrt($value)
    }

    if ($t.T -eq "op" -and $t.V -eq "(") {
        $value = Parse-Expr
        $close = Read-Token
        if ($null -eq $close -or $close.T -ne "op" -or $close.V -ne ")") {
            throw "Manca una parentesi chiusa."
        }
        return $value
    }

    throw "Espressione non valida."
}

function Invoke-CalcInner([string]$source) {
    $text = $source.Trim()
    if ($text -eq "") { throw "Espressione vuota." }
    if ($text -notmatch '^[0-9\.\+\-\*/\^\(\)\s%a-z]+$') {
        throw "Caratteri non ammessi nell'espressione."
    }
    $words = [regex]::Matches($text, '[a-z]+')
    foreach ($w in $words) {
        if ($w.Value -ne "sqrt") { throw "Testo non ammesso: $($w.Value)." }
    }

    $script:calcTokens = @()
    $i = 0
    while ($i -lt $text.Length) {
        $ch = $text[$i]
        if ([char]::IsWhiteSpace($ch)) { $i++; continue }

        if ([char]::IsDigit($ch) -or $ch -eq '.') {
            $m = [regex]::Match($text.Substring($i), '^(?:\d+(?:\.\d+)?|\.\d+)')
            if (-not $m.Success) { throw "Numero non valido." }
            $num = 0.0
            if (-not [double]::TryParse($m.Value, [Globalization.NumberStyles]::Float, $inv, [ref]$num)) {
                throw "Numero non valido."
            }
            $script:calcTokens += @{ T = "num"; V = $num }
            $i += $m.Length
            continue
        }

        if ($ch -eq 's') {
            if ($text.Substring($i) -match '^sqrt(?![a-z])') {
                $script:calcTokens += @{ T = "func"; V = "sqrt" }
                $i += 4
                continue
            }
            throw "Testo non ammesso."
        }

        if ('+-*/^()%'.IndexOf($ch) -ge 0) {
            $script:calcTokens += @{ T = "op"; V = [string]$ch }
            $i++
            continue
        }

        throw "Carattere non ammesso: $ch"
    }

    $script:calcPos = 0
    $value = Parse-Expr
    if ($script:calcPos -lt $script:calcTokens.Count) {
        throw "Espressione non valida (parte finale non riconosciuta)."
    }
    return $value
}

function Invoke-Calc([string]$expression) {
    $text = $expression.Trim().ToLowerInvariant()
    $text = $text -replace '(?i)^(calcolatrice|calcola|calcolare|quanto\s+fa|quanto\s+e)\b\s*', ''
    if ([string]::IsNullOrWhiteSpace($text)) { throw "Scrivi un'espressione." }

    # Virgola decimale tra due cifre
    $text = [regex]::Replace($text, '(\d),(\d)', '$1.$2')

    # Radice
    $text = [regex]::Replace($text, '\bradice\s+(?:quadrata\s+)?di\b', 'sqrt')
    $text = [regex]::Replace($text, '\bsqrt\s+di\b', 'sqrt')

    # Percentuale di: "25% di 80"
    $percentOf = [regex]::Match($text, '^(.+?)\s*%\s*(?:di|del|dello|della|degli|delle)\s*(.+)$')
    if ($percentOf.Success) {
        $left = Invoke-Calc $percentOf.Groups[1].Value
        $right = Invoke-Calc $percentOf.Groups[2].Value
        return ($left / 100.0) * $right
    }

    # Aumento o sconto percentuale: "80 - 15%" diventa "(80 - (80*15/100))"
    $text = [regex]::Replace($text, '(\d+(?:\.\d+)?)\s*([+\-])\s*(\d+(?:\.\d+)?)\s*%', '($1 $2 ($1*$3/100))')

    return Invoke-CalcInner $text
}

if ($command -eq "aiuto") {
    Show-Help
    exit 0
}

if ([string]::IsNullOrWhiteSpace($query)) {
    Show-Help
    exit 0
}

try {
    $result = Invoke-Calc $query
    Write-Output "$query = $(Format-Result $result)"
} catch {
    Write-Output "Non posso calcolare: $($_.Exception.Message)"
    Write-Output 'Esempi: "(120*4)/3", "12,5 + 7", "25% di 80", "80 - 15%", "radice di 2", "2^10".'
}
