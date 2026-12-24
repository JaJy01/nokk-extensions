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

function Pick-Char([string]$set) {
    return $set[(Get-RandomInt $set.Length)]
}

function Shuffle-String([string[]]$chars) {
    for ($i = $chars.Count - 1; $i -gt 0; $i--) {
        $j = Get-RandomInt ($i + 1)
        $tmp = $chars[$i]
        $chars[$i] = $chars[$j]
        $chars[$j] = $tmp
    }
    return ($chars -join '')
}

function Remove-Prefix([string]$text, [string[]]$words) {
    $result = $text.Trim()
    foreach ($w in $words) {
        $result = $result -replace ('(?i)^' + [regex]::Escape($w) + '\b\s*'), ''
    }
    return $result.Trim()
}

$lower = "abcdefghijklmnopqrstuvwxyz"
$upper = "ABCDEFGHIJKLMNOPQRSTUVWXYZ"
$digits = "0123456789"
$symbols = "!@#$%^&*-_=+?"

$words = @(
    "albero", "acqua", "amico", "amore", "angolo", "anima", "anno", "aria", "arancia", "arte",
    "autunno", "avventura", "bacio", "bambino", "barca", "basilico", "bicicletta", "bosco", "bottiglia", "braccio",
    "burro", "caffe", "calma", "camera", "camino", "campo", "candela", "cane", "cappello", "carta",
    "casa", "cavallo", "cena", "cibo", "cielo", "cipolla", "colore", "corallo", "cucchiaio", "cuore",
    "danza", "deserto", "dolce", "dorato", "elefante", "energia", "estate", "faro", "festa", "fiore",
    "fiume", "foglia", "foresta", "forno", "fragola", "fresco", "fuoco", "gatto", "gelato", "giallo",
    "giorno", "gioco", "giardino", "gomma", "grano", "inverno", "isola", "lago", "lampo", "lanterna",
    "latte", "leone", "libro", "limone", "luna", "luce", "mago", "mano", "mare", "mattina",
    "mela", "melodia", "mese", "montagna", "morbido", "musica", "nebbia", "neve", "notte", "nuvola",
    "oceano", "onda", "oro", "orso", "pane", "panna", "parco", "passo", "pasta", "pecora",
    "pesca", "piede", "pietra", "pineta", "pioggia", "pizza", "ponte", "porta", "prato", "primavera",
    "quadro", "rana", "raggio", "regalo", "riso", "roccia", "rosa", "sabbia", "sale", "sapone",
    "scarpa", "scuola", "sera", "sedia", "sole", "sogno", "specchio", "stella", "storia", "tavolo",
    "tazza", "teatro", "tetto", "tigre", "torre", "treno", "tulipano", "uccello", "uva", "vacanza",
    "valle", "vaso", "vela", "vento", "verde", "viaggio", "vino", "violino", "vulcano", "zaino",
    "zucchero"
)

try {
    if ($command -eq "frasetta") {
        $rest = Remove-Prefix $query @("frasetta", "passphrase", "password", "genera", "parole", "frasi")
        $count = 4
        if ($rest -match '(\d+)') { $count = [int]$Matches[1] }
        if ($count -lt 3 -or $count -gt 8) {
            Write-Output "Numero di parole non valido: usa un valore tra 3 e 8 (default 4)."
            exit 0
        }
        $chosen = @()
        for ($i = 0; $i -lt $count; $i++) {
            $chosen += $words[(Get-RandomInt $words.Count)]
        }
        $passphrase = $chosen -join '-'
        Write-Output $passphrase
        Write-Output "Frasetta di $count parole. Non viene salvata: copiala ora."
        exit 0
    }

    $rest = Remove-Prefix $query @("genera", "password", "generatore", "crea", "nuova")
    $length = 16
    if ($rest -match '(\d+)') { $length = [int]$Matches[1] }
    if ($length -lt 8 -or $length -gt 64) {
        Write-Output "Lunghezza non valida: usa un numero tra 8 e 64 (default 16)."
        exit 0
    }

    $excludeSymbols = $rest -match '(?i)\b(?:senza|no|niente|escludi)\s+(?:i\s+)?simboli\b'
    $excludeDigits = $rest -match '(?i)\b(?:senza|no|niente|escludi)\s+(?:i\s+)?numeri\b'

    $sets = @()
    $sets += $lower
    $sets += $upper
    if (-not $excludeDigits) { $sets += $digits }
    if (-not $excludeSymbols) { $sets += $symbols }
    $pool = $sets -join ''

    $chars = @()
    foreach ($set in $sets) {
        $chars += Pick-Char $set
    }
    while ($chars.Count -lt $length) {
        $chars += Pick-Char $pool
    }

    $password = Shuffle-String ([string[]]$chars)
    Write-Output $password

    $notes = @()
    if ($excludeSymbols) { $notes += "senza simboli" }
    if ($excludeDigits) { $notes += "senza numeri" }
    $extra = ""
    if ($notes.Count -gt 0) { $extra = " (" + ($notes -join ", ") + ")" }
    Write-Output "Password di $length caratteri$extra. Non viene salvata: copiala ora."
} catch {
    Write-Output "Impossibile generare la password: $($_.Exception.Message)"
} finally {
    if ($null -ne $script:rng) { $script:rng.Dispose() }
}
