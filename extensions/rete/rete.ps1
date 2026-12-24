$ErrorActionPreference = "Stop"

$command = "$env:NOKK_EXTENSION_COMMAND".Trim().ToLowerInvariant()
$query = "$env:NOKK_LAUNCHER_QUERY".Trim()
$inv = [Globalization.CultureInfo]::InvariantCulture

function Remove-Prefix([string]$text, [string[]]$words) {
    $result = $text.Trim()
    foreach ($w in $words) {
        $result = $result -replace ('(?i)^' + [regex]::Escape($w) + '\b\s*'), ''
    }
    return $result.Trim()
}

function Show-Help {
    Write-Output "Rete (sola lettura)"
    Write-Output 'IP locali e pubblico: "rete ip".'
    Write-Output 'WiFi connesso: "rete wifi".'
    Write-Output 'Ping con 4 pacchetti: "ping google.com".'
}

function Get-LocalIps {
    $list = @()
    try {
        $interfaces = [System.Net.NetworkInformation.NetworkInterface]::GetAllNetworkInterfaces()
        foreach ($nic in $interfaces) {
            if ($nic.OperationalStatus -ne [System.Net.NetworkInformation.OperationalStatus]::Up) { continue }
            if ($nic.NetworkInterfaceType -eq [System.Net.NetworkInformation.NetworkInterfaceType]::Loopback) { continue }
            $props = $nic.GetIPProperties()
            foreach ($addr in $props.UnicastAddresses) {
                if ($addr.Address.AddressFamily -eq [System.Net.Sockets.AddressFamily]::InterNetwork) {
                    $ip = $addr.Address.ToString()
                    if ($ip.StartsWith("169.254.")) { continue }
                    $list += @{ Name = $nic.Name; Ip = $ip }
                }
            }
        }
    } catch {
    }
    return $list
}

function Get-PublicIp {
    try { [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12 } catch { }
    $sources = @("https://api.ipify.org", "https://ifconfig.me/ip")
    foreach ($url in $sources) {
        try {
            $response = Invoke-WebRequest -Uri $url -UseBasicParsing -TimeoutSec 3 -ErrorAction Stop
            $text = "$($response.Content)".Trim()
            if ($text -match '^\d{1,3}(\.\d{1,3}){3}$') { return $text }
        } catch {
        }
    }
    return $null
}

try {
    switch ($command) {
        "ip" {
            $ips = @(Get-LocalIps)
            if ($ips.Count -eq 0) {
                Write-Output "Nessuna interfaccia di rete attiva."
                Write-Output "IP pubblico: non disponibile."
                exit 0
            }
            Write-Output "IP locali:"
            foreach ($entry in $ips) {
                Write-Output "- $($entry.Name): $($entry.Ip)"
            }
            $public = Get-PublicIp
            if ($null -ne $public) {
                Write-Output "IP pubblico: $public"
            } else {
                Write-Output "IP pubblico: non disponibile (rete assente o bloccata)."
            }
        }
        "wifi" {
            $lines = @()
            try {
                $lines = @(& netsh wlan show interfaces 2>$null)
            } catch {
                Write-Output "Impossibile leggere lo stato del WiFi."
                exit 0
            }
            $ssid = $null
            $state = $null
            foreach ($line in $lines) {
                $s = "$line"
                if ($null -eq $ssid -and $s -match '^\s*SSID\s*:\s*(.+?)\s*$') {
                    $ssid = $Matches[1]
                } elseif ($s -match '^\s*(Stato|State)\s*:\s*(.+?)\s*$') {
                    if ($null -eq $state) { $state = $Matches[2] }
                }
            }
            if ($null -ne $ssid) {
                Write-Output "WiFi connesso: $ssid"
                if ($null -ne $state) { Write-Output "Stato: $state" }
            } else {
                Write-Output "Nessun WiFi connesso o scheda WiFi non disponibile."
            }
        }
        "ping" {
            $target = Remove-Prefix $query @("rete", "ping", "pinga", "esegui")
            if ([string]::IsNullOrWhiteSpace($target) -or $target -notmatch '^[A-Za-z0-9][A-Za-z0-9.\-]{0,252}$' -or $target.Contains("..")) {
                Write-Output "Indica un host valido, per esempio: ping google.com"
                exit 0
            }
            try {
                $replies = @(Test-Connection -ComputerName $target -Count 4 -ErrorAction Stop)
            } catch {
                Write-Output "Ping a $target non riuscito: $($_.Exception.Message)"
                exit 0
            }
            $times = @()
            foreach ($r in $replies) {
                $time = $null
                foreach ($prop in @("ResponseTime", "RoundtripTime", "Latency")) {
                    $p = $r.PSObject.Properties[$prop]
                    if ($null -ne $p -and $null -ne $p.Value) {
                        $time = [double]$p.Value
                        break
                    }
                }
                if ($null -ne $time) { $times += $time }
            }
            if ($times.Count -eq 0) {
                Write-Output "Ping a $target non riuscito: nessuna risposta."
                exit 0
            }
            $min = ($times | Measure-Object -Minimum).Minimum
            $max = ($times | Measure-Object -Maximum).Maximum
            $avg = ($times | Measure-Object -Average).Average
            Write-Output "Ping ${target}: $($times.Count)/4 risposte"
            Write-Output ("Tempi: min {0} ms, media {1} ms, max {2} ms" -f [Math]::Round($min, 1).ToString($inv), [Math]::Round($avg, 1).ToString($inv), [Math]::Round($max, 1).ToString($inv))
        }
        default {
            Show-Help
        }
    }
} catch {
    Write-Output "Errore di rete: $($_.Exception.Message)"
}
