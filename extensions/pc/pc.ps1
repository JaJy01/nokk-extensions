$ErrorActionPreference = "Stop"

$command = "$env:NOKK_EXTENSION_COMMAND".Trim().ToLowerInvariant()

function Initialize-Native {
    if (-not ("NokkUser32" -as [type])) {
        Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;

public static class NokkUser32 {
    [DllImport("user32.dll", SetLastError = true)]
    public static extern void keybd_event(byte bVk, byte bScan, uint dwFlags, UIntPtr dwExtraInfo);

    [DllImport("user32.dll", CharSet = CharSet.Auto)]
    public static extern IntPtr SendMessage(IntPtr hWnd, uint Msg, IntPtr wParam, IntPtr lParam);

    [DllImport("Shell32.dll", CharSet = CharSet.Unicode)]
    public static extern int SHEmptyRecycleBin(IntPtr hwnd, string pszRootPath, uint dwFlags);

    [DllImport("powrprof.dll", SetLastError = true)]
    public static extern bool SetSuspendState(bool hibernate, bool forceCritical, bool disableWakeEvent);
}
'@
    }
}

function Send-Key([byte]$vk) {
    [NokkUser32]::keybd_event($vk, 0, 0, [UIntPtr]::Zero)
    Start-Sleep -Milliseconds 30
    [NokkUser32]::keybd_event($vk, 0, 2, [UIntPtr]::Zero)
}

function Show-Help {
    Write-Output "Controllo PC"
    Write-Output "Volume: volume su, volume giu, muto."
    Write-Output "Schermo: blocca, spegni schermo."
    Write-Output "Sistema: spegni (60 secondi), annulla, sospendi, cestino."
}

try {
    switch ($command) {
        "volume-su" {
            Initialize-Native
            for ($i = 0; $i -lt 5; $i++) { Send-Key 0xAF }
            Write-Output "Volume alzato."
        }
        "volume-giu" {
            Initialize-Native
            for ($i = 0; $i -lt 5; $i++) { Send-Key 0xAE }
            Write-Output "Volume abbassato."
        }
        "muto" {
            Initialize-Native
            Send-Key 0xAD
            Write-Output "Audio silenziato o riattivato."
        }
        "blocca" {
            Start-Process -FilePath "rundll32.exe" -ArgumentList "user32.dll,LockWorkStation" | Out-Null
            Write-Output "Blocco dello schermo in corso."
        }
        "spegni" {
            $proc = Start-Process -FilePath "shutdown.exe" -ArgumentList @("/s", "/t", "60") -WindowStyle Hidden -PassThru -Wait
            if ($proc.ExitCode -eq 0) {
                Write-Output "Spegnimento programmato tra 60 secondi. Per annullare scrivi: pc annulla"
            } else {
                Write-Output "Spegnimento non riuscito (codice $($proc.ExitCode))."
            }
        }
        "annulla" {
            $proc = Start-Process -FilePath "shutdown.exe" -ArgumentList @("/a") -WindowStyle Hidden -PassThru -Wait
            if ($proc.ExitCode -eq 0) {
                Write-Output "Spegnimento annullato."
            } else {
                Write-Output "Nessuno spegnimento in sospeso."
            }
        }
        "sospendi" {
            Initialize-Native
            Write-Output "Sospensione in corso..."
            $ok = [NokkUser32]::SetSuspendState($false, $false, $false)
            if (-not $ok) {
                Write-Output "Impossibile sospendere il PC."
            }
        }
        "cestino" {
            Initialize-Native
            # SHERB_NOCONFIRMATION (1) + SHERB_NOPROGRESSUI (2) + SHERB_NOSOUND (4)
            $hr = [NokkUser32]::SHEmptyRecycleBin([IntPtr]::Zero, $null, 7)
            if ($hr -eq 0) {
                Write-Output "Cestino svuotato."
            } elseif ($hr -eq 1) {
                Write-Output "Il cestino era gia vuoto."
            } else {
                Write-Output ("Svuotamento del cestino non riuscito (codice 0x{0:X8})." -f $hr)
            }
        }
        "spegni-schermo" {
            Initialize-Native
            # HWND_BROADCAST, WM_SYSCOMMAND, SC_MONITORPOWER, monitor off
            [NokkUser32]::SendMessage([IntPtr]0xFFFF, 0x0112, [IntPtr]0xF170, [IntPtr]2) | Out-Null
            Write-Output "Schermo spento."
        }
        default {
            Show-Help
        }
    }
} catch {
    Write-Output "Operazione non riuscita: $($_.Exception.Message)"
}
