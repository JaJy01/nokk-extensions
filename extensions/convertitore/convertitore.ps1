$ErrorActionPreference = "Stop"

$settingsFile = Join-Path $PSScriptRoot "settings.json"
$command = "$env:NOKK_EXTENSION_COMMAND".Trim().ToLowerInvariant()
$query = "$env:NOKK_LAUNCHER_QUERY".Trim()
$inv = [Globalization.CultureInfo]::InvariantCulture

function Get-Rate {
    $rate = 1.08
    if (Test-Path -LiteralPath $settingsFile) {
        try {
            $data = Get-Content -LiteralPath $settingsFile -Raw -Encoding UTF8 | ConvertFrom-Json
            $value = [double]$data.eur_usd
            if ($value -ge 0.1 -and $value -le 10) { $rate = $value }
        } catch {
            $rate = 1.08
        }
    }
    return $rate
}

function Save-Rate([double]$value) {
    @{ eur_usd = $value } | ConvertTo-Json | Set-Content -LiteralPath $settingsFile -Encoding UTF8
}

function Format-Num([double]$value) {
    if ([double]::IsNaN($value) -or [double]::IsInfinity($value)) { return "?" }
    $rounded = [Math]::Round($value, 6)
    if ($rounded -eq 0) { return "0" }
    $abs = [Math]::Abs($rounded)
    if ($abs -ge 1000000000 -or $abs -lt 0.000001) {
        return $rounded.ToString("0.######E+0", $inv)
    }
    return $rounded.ToString("0.######", $inv)
}

function Parse-Number([string]$text) {
    $raw = $text.Replace(',', '.')
    $value = 0.0
    if (-not [double]::TryParse($raw, [Globalization.NumberStyles]::Float, $inv, [ref]$value)) {
        return $null
    }
    return $value
}

$units = @{}
function Add-Unit([string[]]$names, [string]$cat, [double]$factor, [string]$label) {
    foreach ($n in $names) {
        $units[$n] = @{ Cat = $cat; Factor = $factor; Label = $label; Key = $label.ToLowerInvariant() }
    }
}

# Lunghezza (base: metro)
Add-Unit @("mm", "millimetro", "millimetri") "lunghezza" 0.001 "mm"
Add-Unit @("cm", "centimetro", "centimetri") "lunghezza" 0.01 "cm"
Add-Unit @("m", "metro", "metri") "lunghezza" 1 "m"
Add-Unit @("km", "chilometro", "chilometri", "kilometro", "kilometri") "lunghezza" 1000 "km"
Add-Unit @("pollice", "pollici", "inch", "inches") "lunghezza" 0.0254 "pollici"
Add-Unit @("piede", "piedi", "ft", "foot", "feet") "lunghezza" 0.3048 "piedi"
Add-Unit @("miglio", "miglia", "mi", "mile", "miles") "lunghezza" 1609.344 "miglia"
Add-Unit @("iarda", "iarde", "yd", "yard", "yards") "lunghezza" 0.9144 "iarde"

# Peso e massa (base: grammo)
Add-Unit @("g", "grammo", "grammi") "massa" 1 "g"
Add-Unit @("kg", "chilo", "chili", "chilogrammo", "chilogrammi", "kilogrammo", "kilogrammi") "massa" 1000 "kg"
Add-Unit @("libbra", "libbre", "lb", "lbs", "pound", "pounds") "massa" 453.59237 "libbre"
Add-Unit @("oncia", "once", "oz", "ounce", "ounces") "massa" 28.349523125 "once"

# Temperatura (conversioni speciali)
Add-Unit @("celsius", "centigradi", "centigrado", "gradi", "grado", "c") "temperatura" 1 "celsius"
Add-Unit @("fahrenheit", "farenheit", "f") "temperatura" 1 "fahrenheit"
Add-Unit @("kelvin", "k") "temperatura" 1 "kelvin"

# Tempo (base: secondo)
Add-Unit @("secondo", "secondi", "s", "sec", "second", "seconds") "tempo" 1 "secondi"
Add-Unit @("minuto", "minuti", "min", "minute", "minutes") "tempo" 60 "minuti"
Add-Unit @("ora", "ore", "h", "hour", "hours") "tempo" 3600 "ore"
Add-Unit @("giorno", "giorni", "d", "day", "days") "tempo" 86400 "giorni"

# Volume (base: litro)
Add-Unit @("ml", "millilitro", "millilitri") "volume" 0.001 "ml"
Add-Unit @("cl", "centilitro", "centilitri") "volume" 0.01 "cl"
Add-Unit @("l", "litro", "litri", "lt", "liter", "liters", "litre", "litres") "volume" 1 "litri"
Add-Unit @("gallone", "galloni", "gal", "gallon", "gallons") "volume" 3.785411784 "galloni"

# Valute (base: euro, tasso salvato in settings.json)
Add-Unit @("euro", "eur") "valuta" 1 "euro"
Add-Unit @("dollaro", "dollari", "usd", "dollar", "dollars") "valuta" 1 "dollari"

function Convert-Temperature([double]$value, [string]$from, [string]$to) {
    $celsius = 0.0
    switch ($from) {
        "celsius" { $celsius = $value }
        "fahrenheit" { $celsius = ($value - 32.0) * 5.0 / 9.0 }
        default { $celsius = $value - 273.15 }
    }
    switch ($to) {
        "celsius" { return $celsius }
        "fahrenheit" { return $celsius * 9.0 / 5.0 + 32.0 }
        default { return $celsius + 273.15 }
    }
}

function Show-Currency([double]$value, [string]$from, [string]$to, [double]$rate) {
    # Normalizza i nomi chiave: celsius/fahrenheit/kelvin e euro/dollari
    $result = 0.0
    if ($from -eq "euro" -and $to -eq "dollari") {
        $result = $value * $rate
    } elseif ($from -eq "dollari" -and $to -eq "euro") {
        $result = $value / $rate
    } else {
        Write-Output "Non posso convertire $from in $to."
        return
    }
    Write-Output "$(Format-Num $value) $from = $(Format-Num $result) $to (tasso: 1 euro = $(Format-Num $rate) dollari)"
}

function Show-Help {
    Write-Output "Convertitore di unita e valute"
    Write-Output 'Scrivi per esempio: "10 km in miglia", "3 kg in libbre", "20 gradi in fahrenheit", "1 ora in minuti", "80 euro in dollari".'
    Write-Output "Usa 'in' oppure 'a' come separatore. Numeri con virgola o punto."
    Write-Output "Lunghezza: mm, cm, m, km, pollici, piedi, miglia, iarde."
    Write-Output "Massa: g, kg, libbre, once."
    Write-Output "Temperatura: celsius (anche gradi), fahrenheit, kelvin."
    Write-Output "Tempo: secondi, minuti, ore, giorni."
    Write-Output "Volume: ml, cl, l, galloni."
    Write-Output "Valute: euro, dollari (usa il comando valuta per impostare il tasso, esempio: 1 euro = 1.08 dollari)."
    Write-Output "Tasso euro/dollaro attuale: 1 euro = $(Format-Num (Get-Rate)) dollari."
}

switch ($command) {
    "aiuto" {
        Show-Help
        exit 0
    }
    "valuta" {
        $text = $query
        $text = $text -replace '(?i)^(convertitore|converti|valuta|imposta|tasso|cambia)\b\s*', ''
        $text = $text -replace '(?i)^(il\s+)?(tasso|cambio)\s+', ''
        $rate = $null
        $m = [regex]::Match($text, '(?i)(\d+(?:[.,]\d+)?)\s*euro[s]?\s*=\s*(\d+(?:[.,]\d+)?)\s*dollar')
        if ($m.Success) {
            $a = Parse-Number $m.Groups[1].Value
            $b = Parse-Number $m.Groups[2].Value
            if ($null -ne $a -and $null -ne $b -and $a -gt 0) { $rate = $b / $a }
        } else {
            $m = [regex]::Match($text, '(?i)(\d+(?:[.,]\d+)?)\s*dollar[oi]?[a-z]*\s*=\s*(\d+(?:[.,]\d+)?)\s*euro')
            if ($m.Success) {
                $a = Parse-Number $m.Groups[1].Value
                $b = Parse-Number $m.Groups[2].Value
                if ($null -ne $a -and $null -ne $b -and $b -gt 0) { $rate = $a / $b }
            } else {
                $m = [regex]::Match($text, '^(\d+(?:[.,]\d+)?)$')
                if ($m.Success) { $rate = Parse-Number $m.Groups[1].Value }
            }
        }
        if ($null -eq $rate) {
            Write-Output "Tasso euro/dollaro attuale: 1 euro = $(Format-Num (Get-Rate)) dollari."
            Write-Output "Per impostarlo scrivi per esempio: valuta 1 euro = 1.08 dollari"
            exit 0
        }
        if ($rate -lt 0.1 -or $rate -gt 10) {
            Write-Output "Tasso non valido: $(Format-Num $rate). Usa un valore tra 0.1 e 10 (per esempio 1 euro = 1.08 dollari)."
            exit 0
        }
        try {
            Save-Rate $rate
            Write-Output "Tasso euro/dollaro impostato: 1 euro = $(Format-Num $rate) dollari."
        } catch {
            Write-Output "Impossibile salvare il tasso: $($_.Exception.Message)"
        }
        exit 0
    }
    "converti" {
        $work = $query.ToLowerInvariant()
        $work = $work -replace "[\u00B0]", ""
        $work = $work -replace '(?i)\bgradi\s+celsius\b', 'gradi'
        $work = $work -replace '(?i)\bgradi\s+fahrenheit\b', 'fahrenheit'
        $work = $work -replace '(?i)\bgradi\s+kelvin\b', 'kelvin'

        $match = [regex]::Match($work, '(-?\d+(?:[.,]\d+)?)\s*([a-z]+)\s+(?:in|a)\s+([a-z]+)')
        if (-not $match.Success) {
            if ([string]::IsNullOrWhiteSpace($query)) {
                Show-Help
            } else {
                Write-Output "Non ho capito la richiesta. Scrivi per esempio: 10 km in miglia, 80 euro in dollari, 20 gradi in fahrenheit."
            }
            exit 0
        }

        $value = Parse-Number $match.Groups[1].Value
        $fromKey = $match.Groups[2].Value
        $toKey = $match.Groups[3].Value

        if (-not $units.ContainsKey($fromKey) -or -not $units.ContainsKey($toKey)) {
            $missing = if (-not $units.ContainsKey($fromKey)) { $fromKey } else { $toKey }
            Write-Output "Unita non riconosciuta: $missing. Scrivi aiuto per l'elenco delle unita."
            exit 0
        }
        if ($null -eq $value) {
            Write-Output "Numero non valido. Usa per esempio 10 km in miglia."
            exit 0
        }

        $from = $units[$fromKey]
        $to = $units[$toKey]
        if ($from.Cat -ne $to.Cat) {
            Write-Output "Non posso convertire $($from.Label) in $($to.Label): sono misure diverse."
            exit 0
        }

        if ($from.Cat -eq "temperatura") {
            $result = Convert-Temperature $value $from.Key $to.Key
            Write-Output "$(Format-Num $value) $($from.Label) = $(Format-Num $result) $($to.Label)"
            exit 0
        }

        if ($from.Cat -eq "valuta") {
            $rate = Get-Rate
            if ($from.Key -eq "euro") {
                $result = $value * $rate
            } else {
                $result = $value / $rate
            }
            Write-Output "$(Format-Num $value) $($from.Label) = $(Format-Num $result) $($to.Label) (tasso: 1 euro = $(Format-Num $rate) dollari)"
            exit 0
        }

        $result = $value * $from.Factor / $to.Factor
        Write-Output "$(Format-Num $value) $($from.Label) = $(Format-Num $result) $($to.Label)"
        exit 0
    }
    default {
        Show-Help
        exit 0
    }
}
