# Watches a run of scripts\play-logged.ps1: waits for a new folder under out\runs (or attaches to a run that
# is still going), and reports line by line on stdout: the start, each new kind of warning or error (once
# per kind), the state every two minutes, a log that goes quiet, and the end with the summary.
# -LiveSeconds <n>: also a LIVE line every n seconds with the latest frame, submitting thread, memory, card,
#   host lists and pools, and at once each A/B phase and each answer to scripts\ask.ps1 (with its memory map).
# -Replay <run>: the LIVE line and those lines of a run that ended, read at once (to see one, or to test this).
param([int]$DigestSeconds = 120, [int]$MaxEvents = 45, [int]$LiveSeconds = 0, [string]$Replay)
$runs = Join-Path (Split-Path $PSScriptRoot) 'out\runs'
New-Item -ItemType Directory -Force $runs | Out-Null
function Say([string]$text) { [Console]::Out.WriteLine($text); [Console]::Out.Flush() }
function Short([string]$text, [int]$n = 420) { if ($text.Length -gt $n) { $text.Substring(0, $n) + ' ...' } else { $text } }

$known = @(Get-ChildItem $runs -Directory | ForEach-Object Name)
$run = if ($Replay) { (Resolve-Path $Replay).Path } else { $null }
$attached = $false
$newest = Get-ChildItem $runs -Directory | Sort-Object Name | Select-Object -Last 1
if (-not $run -and $newest -and -not (Test-Path (Join-Path $newest.FullName 'summary.txt')) -and (Get-Process victory -ErrorAction SilentlyContinue)) {
    $run = $newest.FullName; $attached = $true
}
while (-not $run) {
    Start-Sleep -Seconds 1
    $new = Get-ChildItem $runs -Directory | Where-Object { $_.Name -notin $known } | Sort-Object Name | Select-Object -Last 1
    if ($new) { $run = $new.FullName }
}
Say "RUN $(if ($attached) { 'already going, attached' } else { 'started' }): $run"

$files = @{ log = (Join-Path $run 'victory.log'); out = (Join-Path $run 'stdout.log') }
$at = @{ log = 0L; out = 0L }
$rest = @{ log = ''; out = '' }
$seen = @{}
$events = 0
$quiet = $attached          # what was there already is counted, not reported
$started = Get-Date
$lastGrowth = Get-Date
$stallSaid = $false
$nextDigest = if ($attached) { 5 } else { 30 }
$nextLive = 10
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
        if ($LiveSeconds -gt 0) {
            if ($which -eq 'log') { $null = Update-Live $line }
            if (-not $quiet) { Say-AtOnce $which $line 900 }
        }
        $level = $null
        if ($line -match 'Z\s+(WARN|ERROR)\s') { $level = $Matches[1] }
        elseif ($line -match $bad) { $level = 'NOTE' }
        elseif ($which -eq 'out' -and $line -match '^(Error|Caused by)') { $level = 'ERROR' }
        if (-not $level) { continue }
        # A kind: the line without its time and without numbers.
        $key = (($line -replace '^\S+Z\s+', '') -replace '0x[0-9a-fA-F]+|\b[0-9a-fA-F]*\d[0-9a-fA-F]*\b', '#')
        if ($key.Length -gt 110) { $key = $key.Substring(0, 110) }
        if ($seen.ContainsKey($key)) { $seen[$key].n++; continue }
        $seen[$key] = @{ n = 1; level = $level; first = $line }
        if ($quiet) { continue }
        $script:events++
        if ($script:events -le $MaxEvents) { Say "$level [$which] $(Short $line)" }
        elseif ($script:events -eq $MaxEvents + 1) { Say "More than $MaxEvents kinds of messages: the rest are only counted (see the end)." }
    }
}

# The latest of each figure the LIVE line shows, from the log's lines as they come.
$live = @{}
$inv = [Globalization.CultureInfo]::InvariantCulture
function Update-Live([string]$line) {
    if ($line -match ' ([\d.]+) fps, ([\d.]+) ms/frame \(([\d.]+) preparing.*?; ([\d.]+) on the GPU; ([\d.]+) copying back.*?(\d+) draws/frame') {
        $live.frame = "$($Matches[1]) fps $($Matches[2]) ms (preparing $($Matches[3]), GPU $($Matches[4]), back $($Matches[5])) $($Matches[6]) draws"
    } elseif ($line -match 'the submitting thread: ([\d.]+) ms asking the write watch.*?, ([\d.]+) in the lists'' steps.*? ([\d.]+) waiting for flights') {
        $live.submit = "watch $($Matches[1]), steps $($Matches[2]), waiting for flights $($Matches[3]) ms"
    } elseif ($line -match 'waited for flights, per frame: ([\d.]+) ms in [\d.]+ waits for (.+?) \+') {
        $ms = [double]::Parse($Matches[1], $inv)
        if (-not $live.flight -or $ms -gt $live.flightMs) { $live.flightMs = $ms; $live.flight = "$ms ms for $($Matches[2])" }
    } elseif ($line -match 'copystat: memory: (\d+) MB private \((\d+) MB of it in memory; the PC has (\d+) MB free') {
        $live.ram = "$($Matches[1]) MB private, $($Matches[2]) in memory, PC $($Matches[3]) free"
    } elseif ($line -match 'video memory as the system counts it.*?the card''s own: budget (\d+) MB, in use (\d+) MB') {
        $live.card = "$($Matches[2])/$($Matches[1]) MB"
    } elseif ($line -match 'memory, what holds it: (\d+) host lists alive') {
        $live.lists = $Matches[1]
    } elseif ($line -match 'host lists idle now (\d+), let go for waiting too long since the start (\d+).*?fits the recording since the start (\d+)') {
        $live.idle = "$($Matches[1]) idle (let go $($Matches[2]), fitted $($Matches[3]))"
    } elseif ($line -match 'lists of ours waiting for a recording (\d+), let go for waiting too long since the start (\d+)') {
        $live.backs = "ours waiting $($Matches[1]) (let go $($Matches[2]))"
    } elseif ($line -match 'shared buffers from blocks.*?(\d+) alive now, ([\d.]+) MB held') {
        $live.shared = "$($Matches[1]) blocks, $($Matches[2]) MB held"
    } elseif ($line -match 'memory growth a minute over the last ([\d.]+) minutes: private ([+-][\d.]+) MB') {
        $live.growth = "$($Matches[2]) MB a minute ($($Matches[1]) min)"
    } elseif ($line -match 'memory map \(.*?write-combined \(buffers shared with the card\) (\d+) MB \((\d+) MB in memory\)') {
        $live.wc = "write-combined $($Matches[1]) MB ($($Matches[2]) in memory)"
    } else { return $false }
    return $true
}
function Format-Live {
    $parts = @("LIVE $([int]((Get-Date) - $started).TotalSeconds) s")
    if ($live.frame) { $parts += $live.frame }
    if ($live.submit) { $parts += "submitting: $($live.submit)$(if ($live.flight) { "; most: $($live.flight)" })" }
    if ($live.ram) { $parts += "RAM $($live.ram)$(if ($live.growth) { ", growth $($live.growth)" })$(if ($live.wc) { ", $($live.wc)" })" }
    if ($live.card) { $parts += "card $($live.card)" }
    if ($live.lists) { $parts += "host lists $($live.lists) alive$(if ($live.idle) { ", $($live.idle)" })$(if ($live.backs) { ", $($live.backs)" })" }
    if ($live.shared) { $parts += "shared pool $($live.shared)" }
    $live.flight = $null; $live.flightMs = 0
    $parts -join ' | '
}
# Lines said at once with -LiveSeconds: A/B phases, answers to scripts\ask.ps1, captures; of stdout.log the
# profiles' and stack dumps' first lines. The memory map (every 30 s or so) only right after `ask.ps1 memory`.
$atOnce = 'A/B phase |asked: |target capture requested|^VIctory: (stacks of|the profile|no profile|no new profile)'
$mapUntil = [datetime]::MinValue
function Say-AtOnce([string]$which, [string]$line, [int]$n) {
    if ($line -match 'asked: memory') { $script:mapUntil = (Get-Date).AddSeconds(10) }
    if ($line -match $atOnce -or ($line -match 'memory map' -and (Get-Date) -lt $mapUntil)) {
        Say "NOW [$which] $(Short ($line -replace '^\S+Z\s+INFO\s+', '') $n)"
    }
}

function Digest {
    $fps = Get-Content $files.log -Tail 400 -ErrorAction SilentlyContinue | Where-Object { $_ -match '[\d.]+ fps, [\d.]+ ms/frame' } | Select-Object -Last 1
    $row = Get-Content (Join-Path $run 'stats.csv') -Tail 1 -ErrorAction SilentlyContinue
    $text = "STATE after $([int]((Get-Date) - $started).TotalSeconds) s"
    if ($row -and $row -notmatch '^time') {
        $c = $row -split ','
        $text += ": CPU $($c[4])%, private $($c[5]) GB, RAM free $($c[7]) GB, commit $($c[8])/$($c[9]) GB, card $($c[10])% $($c[11]) MB $($c[12]) C"
    }
    if ($fps) { $text += " | " + (Short ($fps -replace '^\S+Z\s+INFO\s+', '') 260) } else { $text += ' | no fps line yet' }
    Say $text
}

if ($Replay) {
    $stream = [IO.File]::Open($files.log, 'Open', 'Read', 'ReadWrite')
    $reader = New-Object IO.StreamReader($stream)
    try {
        while ($null -ne ($l = $reader.ReadLine())) {
            $null = Update-Live $l
            Say-AtOnce 'log' $l 300
        }
    } finally { $reader.Dispose() }
    Say (Format-Live)
    return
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
        Say "QUIET: nothing new in the log for 90 s while the process still runs (hung, or in a menu?)."
    }
    if ($elapsed -ge $nextDigest) { Digest; $nextDigest = $elapsed + $DigestSeconds }
    if ($LiveSeconds -gt 0 -and $elapsed -ge $nextLive) { Say (Format-Live); $nextLive = $elapsed + $LiveSeconds }
    if (-not $alive -and ($elapsed -gt 15 -or (Test-Path (Join-Path $run 'summary.txt')))) {
        Start-Sleep -Seconds 4   # the start script writes the summary
        Look 'log' (Read-New 'log'); Look 'out' (Read-New 'out')
        $summary = Join-Path $run 'summary.txt'
        Say "END: the process is gone. $(if (Test-Path $summary) { (Get-Content $summary) -join ' | ' } else { 'No summary.txt (start script cut short?).' })"
        $top = $seen.GetEnumerator() | Sort-Object { $_.Value.n } -Descending | Select-Object -First 12
        foreach ($t in $top) { Say "  $($t.Value.n)x $($t.Value.level): $(Short $t.Value.first 220)" }
        break
    }
    Start-Sleep -Seconds 2
}
