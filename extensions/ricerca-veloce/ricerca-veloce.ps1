$ErrorActionPreference = "Stop"

$command = "$env:NOKK_EXTENSION_COMMAND".Trim().ToLowerInvariant()
$query = "$env:NOKK_LAUNCHER_QUERY".Trim()

$engines = @{
    "google"    = @{ Label = "Google"; Icon = "GO"; Aliases = "google|web"; Url = "https://www.google.com/search?q={0}"; Example = "cerca su google ricetta lasagne" }
    "wikipedia" = @{ Label = "Wikipedia"; Icon = "WK"; Aliases = "wikipedia|wiki"; Url = "https://it.wikipedia.org/w/index.php?search={0}"; Example = "cerca su wikipedia Alan Turing" }
    "youtube"   = @{ Label = "YouTube"; Icon = "YT"; Aliases = "youtube|video"; Url = "https://www.youtube.com/results?search_query={0}"; Example = "cerca su youtube violino" }
    "maps"      = @{ Label = "Google Maps"; Icon = "MP"; Aliases = "google\s+maps|maps|mappe|mappa"; Url = "https://www.google.com/maps/search/?api=1&query={0}"; Example = "cerca su maps Roma" }
    "github"    = @{ Label = "GitHub"; Icon = "GH"; Aliases = "github"; Url = "https://github.com/search?type=repositories&q={0}"; Example = "cerca su github nokk" }
}

function Show-Help {
    Write-Output "Ricerca veloce: apre il browser con una ricerca."
    Write-Output 'Esempi: "cerca su google ricetta lasagne", "wiki Alan Turing", "cerca su youtube violino", "cerca su maps Roma", "cerca su github nokk".'
    Write-Output "Motori disponibili: google, wikipedia (wiki), youtube, maps, github."
}

if (-not $engines.ContainsKey($command)) {
    Show-Help
    exit 0
}

$engine = $engines[$command]
$aliases = $engine.Aliases

$term = $query
$term = $term -replace ('(?i)^(?:cerca\s+(?:su|in|con)\s+|cerca\s+)?(?:' + $aliases + ')\b\s*'), ''
$term = $term -replace '(?i)^cerca\s+', ''
$term = $term.Trim()

if ([string]::IsNullOrWhiteSpace($term)) {
    Write-Output "Scrivi cosa cercare su $($engine.Label). Per esempio: $($engine.Example)"
    exit 0
}

$encoded = [Uri]::EscapeDataString($term)
$url = $engine.Url.Replace("{0}", $encoded)
$title = "$($engine.Label): $term"

@{ title = $title; subtitle = "Apri la ricerca nel browser"; icon = $engine.Icon; action = @{ open = $url } } |
    ConvertTo-Json -Compress -Depth 4
