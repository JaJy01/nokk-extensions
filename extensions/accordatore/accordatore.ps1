$ErrorActionPreference = "Stop"

$settingsFile = Join-Path $PSScriptRoot "settings.json"
$MinA4 = 415.0
$MaxA4 = 466.0
$ToneMs = 4000

function Format-Freq([double]$value) {
    return [string]::Format([Globalization.CultureInfo]::InvariantCulture, "{0:F2}", $value)
}

function Get-A4 {
    $value = 440.0
    if (Test-Path -LiteralPath $settingsFile) {
        try {
            $data = Get-Content -LiteralPath $settingsFile -Raw -Encoding UTF8 | ConvertFrom-Json
            $parsed = [double]$data.a4
            if ($parsed -ge $MinA4 -and $parsed -le $MaxA4) {
                $value = $parsed
            }
        } catch {
            $value = 440.0
        }
    }
    return $value
}

function Save-A4([double]$value) {
    @{ a4 = $value } | ConvertTo-Json | Set-Content -LiteralPath $settingsFile -Encoding UTF8
}

$noteAliases = @(
    @{ Pattern = 'do\s*diesis'; Name = 'Do#'; Pitch = 1 },
    @{ Pattern = 'do#'; Name = 'Do#'; Pitch = 1 },
    @{ Pattern = 'reb'; Name = 'Do#'; Pitch = 1 },
    @{ Pattern = 're\s*bemolle'; Name = 'Do#'; Pitch = 1 },
    @{ Pattern = 're\s*diesis'; Name = 'Re#'; Pitch = 3 },
    @{ Pattern = 're#'; Name = 'Re#'; Pitch = 3 },
    @{ Pattern = 'mib'; Name = 'Re#'; Pitch = 3 },
    @{ Pattern = 'mi\s*bemolle'; Name = 'Re#'; Pitch = 3 },
    @{ Pattern = 'fa\s*diesis'; Name = 'Fa#'; Pitch = 6 },
    @{ Pattern = 'fa#'; Name = 'Fa#'; Pitch = 6 },
    @{ Pattern = 'solb'; Name = 'Fa#'; Pitch = 6 },
    @{ Pattern = 'sol\s*bemolle'; Name = 'Fa#'; Pitch = 6 },
    @{ Pattern = 'sol\s*diesis'; Name = 'Sol#'; Pitch = 8 },
    @{ Pattern = 'sol#'; Name = 'Sol#'; Pitch = 8 },
    @{ Pattern = 'lab'; Name = 'Sol#'; Pitch = 8 },
    @{ Pattern = 'la\s*bemolle'; Name = 'Sol#'; Pitch = 8 },
    @{ Pattern = 'la\s*diesis'; Name = 'La#'; Pitch = 10 },
    @{ Pattern = 'la#'; Name = 'La#'; Pitch = 10 },
    @{ Pattern = 'sib'; Name = 'La#'; Pitch = 10 },
    @{ Pattern = 'si\s*bemolle'; Name = 'La#'; Pitch = 10 },
    @{ Pattern = 'do'; Name = 'Do'; Pitch = 0 },
    @{ Pattern = 're'; Name = 'Re'; Pitch = 2 },
    @{ Pattern = 'mi'; Name = 'Mi'; Pitch = 4 },
    @{ Pattern = 'fa'; Name = 'Fa'; Pitch = 5 },
    @{ Pattern = 'sol'; Name = 'Sol'; Pitch = 7 },
    @{ Pattern = 'la'; Name = 'La'; Pitch = 9 },
    @{ Pattern = 'si'; Name = 'Si'; Pitch = 11 }
)
$scaleNames = @('Do', 'Do#', 'Re', 'Re#', 'Mi', 'Fa', 'Fa#', 'Sol', 'Sol#', 'La', 'La#', 'Si')

function Get-CleanText([string]$text) {
    return $text.ToLowerInvariant()
}

function Find-Note([string]$text) {
    $clean = Get-CleanText $text
    foreach ($alias in $noteAliases) {
        $pattern = '(?:^|[^a-z])' + $alias.Pattern + '(?:$|[^a-z])'
        if ($clean -match $pattern) {
            $match = [regex]::Match($clean, $alias.Pattern + '\s*([3-6])?(?:$|[^a-z0-9])')
            $octave = 4
            if ($match.Success -and $match.Groups[1].Success) {
                $octave = [int]$match.Groups[1].Value
            }
            return @{ Name = $alias.Name; Pitch = $alias.Pitch; Octave = $octave }
        }
    }
    return $null
}

function Get-NoteFrequency([double]$a4, [int]$pitch, [int]$octave) {
    $midi = 12 * ($octave + 1) + $pitch
    $semitonesFromA4 = $midi - 69
    return $a4 * [Math]::Pow(2.0, $semitonesFromA4 / 12.0)
}

function Show-Help([double]$a4) {
    Write-Output "Accordatore per violino"
    Write-Output "Note: Do, Do#, Re, Re#, Mi, Fa, Fa#, Sol, Sol#, La, La#, Si (anche diesis e bemolle)."
    Write-Output 'Suona una nota: scrivi per esempio "accordatore la" oppure "accordatore mi 5" (ottava 3-6, default 4).'
    Write-Output 'Accorda il violino: scrivi "accordatore accorda" (Sol3, Re4, La4, Mi5 in sequenza).'
    Write-Output 'Elenca le frequenze: scrivi "accordatore note".'
    Write-Output 'Imposta il La: scrivi "accordatore imposta il La a 442" (da 415 a 466 Hz).'
    Write-Output "La di riferimento attuale: $(Format-Freq $a4) Hz."
}

function Show-Notes([double]$a4) {
    Write-Output "La di riferimento: $(Format-Freq $a4) Hz"
    for ($pitch = 0; $pitch -lt 12; $pitch++) {
        $frequency = Get-NoteFrequency $a4 $pitch 4
        Write-Output "$($scaleNames[$pitch])4: $(Format-Freq $frequency) Hz"
    }
}

# Generates one WAV for the whole sequence and plays it with winmm PlaySound.
# No dependency on System.Media.SoundPlayer, so it works on Windows PowerShell
# 5.1 and on PowerShell 7. One PlaySound call covers all notes of a sequence.
$toneCode = @'
using System;
using System.IO;
using System.Runtime.InteropServices;

public static class NokkAccordatoreTone {
    [DllImport("winmm.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    private static extern bool PlaySound(string pszSound, IntPtr hmod, uint fdwSound);

    public static bool Play(double[] frequencies, int toneMs, int gapMs) {
        const uint SndSync = 0x00000000;
        const uint SndNoDefault = 0x00000002;
        const uint SndFileName = 0x00020000;
        int sampleRate = 44100;
        int toneSamples = (int)(sampleRate * (toneMs / 1000.0));
        int gapSamples = (int)(sampleRate * (gapMs / 1000.0));
        int gaps = frequencies.Length > 1 ? (frequencies.Length - 1) * gapSamples : 0;
        int totalSamples = frequencies.Length * toneSamples + gaps;
        string path = Path.Combine(Path.GetTempPath(), "nokk-accordatore-" + Guid.NewGuid().ToString("N") + ".wav");
        try {
            using (var stream = new FileStream(path, FileMode.Create, FileAccess.Write))
            using (var writer = new BinaryWriter(stream)) {
                int dataSize = totalSamples * 2;
                writer.Write(System.Text.Encoding.ASCII.GetBytes("RIFF"));
                writer.Write(36 + dataSize);
                writer.Write(System.Text.Encoding.ASCII.GetBytes("WAVE"));
                writer.Write(System.Text.Encoding.ASCII.GetBytes("fmt "));
                writer.Write(16);
                writer.Write((short)1);
                writer.Write((short)1);
                writer.Write(sampleRate);
                writer.Write(sampleRate * 2);
                writer.Write((short)2);
                writer.Write((short)16);
                writer.Write(System.Text.Encoding.ASCII.GetBytes("data"));
                writer.Write(dataSize);
                double fade = sampleRate * 0.02;
                for (int n = 0; n < frequencies.Length; n++) {
                    double step = 2.0 * Math.PI * frequencies[n] / sampleRate;
                    for (int i = 0; i < toneSamples; i++) {
                        double envelope = 1.0;
                        if (i < fade) envelope = i / fade;
                        else if (i > toneSamples - fade) envelope = (toneSamples - i) / fade;
                        double value = Math.Sin(step * i) * 0.35 * envelope;
                        writer.Write((short)(value * short.MaxValue));
                    }
                    if (n < frequencies.Length - 1) {
                        for (int i = 0; i < gapSamples; i++) {
                            writer.Write((short)0);
                        }
                    }
                }
            }
            return PlaySound(path, IntPtr.Zero, SndFileName | SndSync | SndNoDefault);
        } finally {
            try {
                if (File.Exists(path)) File.Delete(path);
            } catch { }
        }
    }
}
'@

function Invoke-Tone([double[]]$frequencies, [int]$toneMs, [int]$gapMs) {
    try {
        if (-not ("NokkAccordatoreTone" -as [type])) {
            Add-Type -TypeDefinition $toneCode -Language CSharp
        }
        $ok = [NokkAccordatoreTone]::Play($frequencies, $toneMs, $gapMs)
        if (-not $ok) {
            Write-Output "Audio non riprodotto: Windows non ha riprodotto il suono."
        }
    } catch {
        Write-Output "Audio non disponibile: impossibile riprodurre il suono in questo ambiente."
    }
}

$a4 = Get-A4
$command = "$env:NOKK_EXTENSION_COMMAND".Trim().ToLowerInvariant()
$query = "$env:NOKK_LAUNCHER_QUERY".Trim()

switch ($command) {
    "frequenza" {
        $match = [regex]::Match($query, '(\d+(?:[.,]\d+)?)')
        if (-not $match.Success) {
            Write-Output "Scrivi la frequenza del La, per esempio: accordatore imposta il La a 442"
            exit 0
        }
        $raw = $match.Groups[1].Value.Replace(',', '.')
        $value = 0.0
        if (-not [double]::TryParse($raw, [Globalization.NumberStyles]::Float, [Globalization.CultureInfo]::InvariantCulture, [ref]$value)) {
            Write-Output "Frequenza non valida. Usa un valore tra 415 e 466 Hz per il La."
            exit 0
        }
        if ($value -lt $MinA4 -or $value -gt $MaxA4) {
            Write-Output "Frequenza non valida: $(Format-Freq $value) Hz. Usa un valore tra 415 e 466 Hz per il La."
            exit 0
        }
        Save-A4 $value
        Write-Output "La4 impostato a $(Format-Freq $value) Hz. Tutte le note seguono questo valore."
    }
    "accorda" {
        $strings = @(
            @{ Name = "Sol3"; Pitch = 7; Octave = 3 },
            @{ Name = "Re4"; Pitch = 2; Octave = 4 },
            @{ Name = "La4"; Pitch = 9; Octave = 4 },
            @{ Name = "Mi5"; Pitch = 4; Octave = 5 }
        )
        $stringMs = 1500
        $gapMs = 250
        $frequencies = @()
        Write-Output "Accordo del violino (La = $(Format-Freq $a4) Hz):"
        foreach ($s in $strings) {
            $frequency = Get-NoteFrequency $a4 $s.Pitch $s.Octave
            $frequencies += $frequency
            Write-Output "$($s.Name) - $(Format-Freq $frequency) Hz"
        }
        Invoke-Tone $frequencies $stringMs $gapMs
    }
    "note" {
        Show-Notes $a4
    }
    "suona" {
        $note = Find-Note $query
        if ($null -eq $note) {
            Write-Output "Indica una nota, per esempio: accordatore la oppure accordatore mi 5."
            Write-Output "Note: Do, Do#, Re, Re#, Mi, Fa, Fa#, Sol, Sol#, La, La#, Si."
            exit 0
        }
        $frequency = Get-NoteFrequency $a4 $note.Pitch $note.Octave
        Write-Output "$($note.Name)$($note.Octave) - $(Format-Freq $frequency) Hz - $([int]($ToneMs / 1000)) secondi"
        Invoke-Tone @($frequency) $ToneMs 0
    }
    default {
        Show-Help $a4
    }
}
