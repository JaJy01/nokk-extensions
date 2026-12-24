$ErrorActionPreference = "Stop"

$command = "$env:NOKK_EXTENSION_COMMAND".Trim().ToLowerInvariant()
$dataDir = Join-Path $env:APPDATA "NOKK\caffeina"
$pidFile = Join-Path $dataDir "pid.txt"
$stopFile = Join-Path $dataDir "stop.flag"

$childCode = @'
$ErrorActionPreference = "Stop"
Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
public static class NokkCaffeinaNative {
    [DllImport("kernel32.dll", SetLastError = true)]
    public static extern uint SetThreadExecutionState(uint esFlags);
}
"@
$dir = Join-Path $env:APPDATA "NOKK\caffeina"
$pidFile = Join-Path $dir "pid.txt"
$stopFile = Join-Path $dir "stop.flag"
Set-Content -LiteralPath $pidFile -Value $PID -Encoding ASCII
try {
    while (-not (Test-Path -LiteralPath $stopFile)) {
        # ES_CONTINUOUS (0x80000000) + ES_SYSTEM_REQUIRED (1) + ES_DISPLAY_REQUIRED (2)
        [NokkCaffeinaNative]::SetThreadExecutionState([uint32]2147483651) | Out-Null
        for ($i = 0; $i -lt 10; $i++) {
            if (Test-Path -LiteralPath $stopFile) { break }
            Start-Sleep -Seconds 2
        }
    }
} finally {
    [NokkCaffeinaNative]::SetThreadExecutionState([uint32]2147483648) | Out-Null
    Remove-Item -LiteralPath $pidFile -Force -ErrorAction SilentlyContinue
    Remove-Item -LiteralPath $stopFile -Force -ErrorAction SilentlyContinue
}
'@

function Get-ActiveProcess {
    if (-not (Test-Path -LiteralPath $pidFile)) { return $null }
    try {
        $text = "$(Get-Content -LiteralPath $pidFile -Raw -ErrorAction Stop)".Trim()
        $id = [int]$text
        $proc = Get-Process -Id $id -ErrorAction Stop
        if ($proc.ProcessName -match '^(powershell|pwsh)$') { return $proc }
    } catch {
    }
    return $null
}

function Clear-StateFiles {
    Remove-Item -LiteralPath $pidFile -Force -ErrorAction SilentlyContinue
    Remove-Item -LiteralPath $stopFile -Force -ErrorAction SilentlyContinue
}

try {
    switch ($command) {
        "attiva" {
            if (-not (Test-Path -LiteralPath $dataDir)) {
                New-Item -ItemType Directory -Path $dataDir -Force | Out-Null
            }
            $existing = Get-ActiveProcess
            if ($null -ne $existing) {
                Write-Output "Caffeina gia attiva (PID $($existing.Id))."
                exit 0
            }
            Clear-StateFiles
            $encoded = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($childCode))
            $startParams = @{ FilePath = "powershell"; ArgumentList = @("-NoProfile", "-WindowStyle", "Hidden", "-EncodedCommand", $encoded); PassThru = $true }
            if ($PSVersionTable.PSEdition -eq "Desktop" -or $IsWindows) { $startParams["WindowStyle"] = "Hidden" }
            $proc = Start-Process @startParams
            Set-Content -LiteralPath $pidFile -Value $proc.Id -Encoding ASCII
            Start-Sleep -Milliseconds 800
            $proc.Refresh()
            if ($proc.HasExited) {
                Clear-StateFiles
                Write-Output "Impossibile avviare la caffeina."
            } else {
                Write-Output "Caffeina attiva (PID $($proc.Id)). Lo schermo resta acceso finche non scrivi: caffeina disattiva"
            }
        }
        "disattiva" {
            $active = Get-ActiveProcess
            if ($null -eq $active) {
                Clear-StateFiles
                Write-Output "Caffeina non attiva."
                exit 0
            }
            if (-not (Test-Path -LiteralPath $dataDir)) {
                New-Item -ItemType Directory -Path $dataDir -Force | Out-Null
            }
            Set-Content -LiteralPath $stopFile -Value "stop" -Encoding ASCII
            $exited = $false
            for ($i = 0; $i -lt 25; $i++) {
                Start-Sleep -Milliseconds 200
                if ($active.HasExited) { $exited = $true; break }
            }
            if (-not $exited) {
                try { Stop-Process -Id $active.Id -Force -ErrorAction Stop } catch { }
            }
            Clear-StateFiles
            Write-Output "Caffeina disattivata."
        }
        "stato" {
            $active = Get-ActiveProcess
            if ($null -ne $active) {
                Write-Output "Caffeina attiva (PID $($active.Id))."
            } else {
                Clear-StateFiles
                Write-Output "Caffeina non attiva."
            }
        }
        default {
            Write-Output "Uso: caffeina attiva, caffeina disattiva, caffeina stato."
        }
    }
} catch {
    Write-Output "Errore caffeina: $($_.Exception.Message)"
}
