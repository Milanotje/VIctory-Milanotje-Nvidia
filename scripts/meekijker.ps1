# Kijkt mee met een run van scripts\play-logged.ps1: wacht op een nieuwe map onder out\runs (of haakt aan bij
# een run die nog loopt), en meldt per regel op stdout: de start, elke nieuwe soort waarschuwing of fout (een
# keer per soort), om de twee minuten de stand, een log dat stilvalt, en het einde met de samenvatting.
param([int]$DigestSeconds = 120, [int]$MaxEvents = 45)
$runs = Join-Path $PSScriptRoot 'runs'
New-Item -ItemType Directory -Force $runs | Out-Null
function Say([string]$text) { [Console]::Out.WriteLine($text); [Console]::Out.Flush() }
function Short([string]$text, [int]$n = 420) { if ($text.Length -gt $n) { $text.Substring(0, $n) + ' ...' } else { $text } }

$known = @(Get-ChildItem $runs -Directory | ForEach-Object Name)
$run = $null
$attached = $false
$newest = Get-ChildItem $runs -Directory | Sort-Object Name | Select-Object -Last 1
if ($newest -and -not (Test-Path (Join-Path $newest.FullName 'summary.txt')) -and (Get-Process victory -ErrorAction SilentlyContinue)) {
    $run = $newest.FullName; $attached = $true
}
while (-not $run) {
    Start-Sleep -Seconds 1
    $new = Get-ChildItem $runs -Directory | Where-Object { $_.Name -notin $known } | Sort-Object Name | Select-Object -Last 1
    if ($new) { $run = $new.FullName }
}
Say "RUN $(if ($attached) { 'loopt al, aangehaakt' } else { 'gestart' }): $run"

$files = @{ log = (Join-Path $run 'victory.log'); out = (Join-Path $run 'stdout.log') }
$at = @{ log = 0L; out = 0L }
$rest = @{ log = ''; out = '' }
$seen = @{}
$events = 0
$quiet = $attached          # wat er al stond wordt geteld, niet gemeld
$started = Get-Date
$lastGrowth = Get-Date
$stallSaid = $false
$nextDigest = if ($attached) { 5 } else { 30 }
$bad = 'panicked|crash|device (was )?(removed|lost|hung)|DXGI_ERROR|DEVICE_REMOVED|os error 1455|out of memory|E_OUTOFMEMORY|unimplemented|access violation|watchdog|fatal'

function Read-New([string]$which) {
    $path = $files[$which]
    if (-not (Test-Path $path)) { return @() }
    $stream = [IO.File]::Open($path, 'Open', 'Read', 'ReadWrite')
    try {
        if ($stream.Length -le $at[$which]) { return @() }
        $null = $stream.Seek($at[$which], 'Begin')
        $buffer = New-Object byte[] ($stream.Length - $at[$which])
        $read = $stream.Read($buffer, 0, $buffer.Length)
        $at[$which] += $read
        $text = $rest[$which] + [Text.Encoding]::UTF8.GetString($buffer, 0, $read)
        $lines = $text -split "`r?`n"
        $rest[$which] = $lines[-1]
        if ($lines.Count -gt 1) { return $lines[0..($lines.Count - 2)] }
        return @()
    } finally { $stream.Dispose() }
}

function Look([string]$which, [string[]]$lines) {
    foreach ($line in $lines) {
        $level = $null
        if ($line -match 'Z\s+(WARN|ERROR)\s') { $level = $Matches[1] }
        elseif ($line -match $bad) { $level = 'LET OP' }
        elseif ($which -eq 'out' -and $line -match '^(Error|Caused by)') { $level = 'ERROR' }
        if (-not $level) { continue }
        # Een soort: de regel zonder tijd en zonder getallen.
        $key = (($line -replace '^\S+Z\s+', '') -replace '0x[0-9a-fA-F]+|\b[0-9a-fA-F]*\d[0-9a-fA-F]*\b', '#')
        if ($key.Length -gt 110) { $key = $key.Substring(0, 110) }
        if ($seen.ContainsKey($key)) { $seen[$key].n++; continue }
        $seen[$key] = @{ n = 1; level = $level; first = $line }
        if ($quiet) { continue }
        $script:events++
        if ($script:events -le $MaxEvents) { Say "$level [$which] $(Short $line)" }
        elseif ($script:events -eq $MaxEvents + 1) { Say "Meer dan $MaxEvents soorten meldingen: de rest wordt alleen geteld (zie het einde)." }
    }
}

function Digest {
    $fps = Get-Content $files.log -Tail 400 -ErrorAction SilentlyContinue | Where-Object { $_ -match '[\d.]+ fps, [\d.]+ ms/frame' } | Select-Object -Last 1
    $row = Get-Content (Join-Path $run 'stats.csv') -Tail 1 -ErrorAction SilentlyContinue
    $text = "STAND na $([int]((Get-Date) - $started).TotalSeconds) s"
    if ($row -and $row -notmatch '^time') {
        $c = $row -split ','
        $text += ": CPU $($c[4])%, prive $($c[5]) GB, RAM vrij $($c[7]) GB, commit $($c[8])/$($c[9]) GB, kaart $($c[10])% $($c[11]) MB $($c[12]) C"
    }
    if ($fps) { $text += " | " + (Short ($fps -replace '^\S+Z\s+INFO\s+', '') 260) } else { $text += ' | nog geen fps-regel' }
    Say $text
}

while ($true) {
    $before = $at.log + $at.out
    Look 'log' (Read-New 'log')
    Look 'out' (Read-New 'out')
    $quiet = $false
    if ($at.log + $at.out -gt $before) { $lastGrowth = Get-Date; $stallSaid = $false }
    # Its own run ends with summary.txt (a later run's process has the same name).
    $alive = [bool](Get-Process victory -ErrorAction SilentlyContinue) -and -not (Test-Path (Join-Path $run 'summary.txt'))
    $elapsed = ((Get-Date) - $started).TotalSeconds
    if ($alive -and -not $stallSaid -and ((Get-Date) - $lastGrowth).TotalSeconds -gt 90) {
        $stallSaid = $true
        Say "STIL: 90 s niets nieuws in het log terwijl het proces nog loopt (hangt het, of staat het in een menu?)."
    }
    if ($elapsed -ge $nextDigest) { Digest; $nextDigest = $elapsed + $DigestSeconds }
    if (-not $alive -and ($elapsed -gt 15 -or (Test-Path (Join-Path $run 'summary.txt')))) {
        Start-Sleep -Seconds 4   # het startscript schrijft de samenvatting
        Look 'log' (Read-New 'log'); Look 'out' (Read-New 'out')
        $summary = Join-Path $run 'summary.txt'
        Say "EINDE: het proces is weg. $(if (Test-Path $summary) { (Get-Content $summary) -join ' | ' } else { 'Geen summary.txt (startscript afgebroken?).' })"
        $top = $seen.GetEnumerator() | Sort-Object { $_.Value.n } -Descending | Select-Object -First 12
        foreach ($t in $top) { Say "  $($t.Value.n)x $($t.Value.level): $(Short $t.Value.first 220)" }
        break
    }
    Start-Sleep -Seconds 2
}
