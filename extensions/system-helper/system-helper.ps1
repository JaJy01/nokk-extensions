$ErrorActionPreference = "Stop"

$command = "$env:NOKK_EXTENSION_COMMAND".Trim().ToLower()

if ($command -eq "ip") {
    $addresses = @(Get-NetIPAddress -AddressFamily IPv4 |
        Where-Object { $_.IPAddress -ne "127.0.0.1" -and $_.IPAddress -notlike "169.254.*" } |
        Select-Object -ExpandProperty IPAddress -Unique)
    if ($addresses.Count -eq 0) {
        Write-Output "Nessun indirizzo IP locale trovato."
        exit 0
    }
    Write-Output ("Indirizzi IP locali: " + ($addresses -join ", "))
    exit 0
}

$os = Get-CimInstance Win32_OperatingSystem
$drive = Get-PSDrive -Name C -ErrorAction SilentlyContinue
$freeDisk = if ($drive) { "{0:N1} GB" -f ($drive.Free / 1GB) } else { "non disponibile" }
$freeRam = "{0:N1} GB" -f ($os.FreePhysicalMemory / 1MB)
$totalRam = "{0:N1} GB" -f ($os.TotalVisibleMemorySize / 1MB)
$boot = $os.LastBootUpTime.ToString("dd/MM/yyyy HH:mm")

Write-Output "Utente: $env:USERNAME"
Write-Output "Computer: $env:COMPUTERNAME"
Write-Output "Sistema: $($os.Caption)"
Write-Output "Avvio: $boot"
Write-Output "Memoria libera: $freeRam su $totalRam"
Write-Output "Disco C: libero: $freeDisk"
