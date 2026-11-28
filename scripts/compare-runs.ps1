# Puts runs of scripts\play-logged.ps1 side by side (docs/PLAN-NVIDIA.md, D2).
#   scripts\compare-runs.ps1 out\runs\<a> out\runs\<b> [-From2 21:18:47 -To2 21:20:48]
# Only world frames count: frame lines with 500 draws or more and no pipelines being made.
# -From/-To (local time, HH:mm:ss) limit a run to a window, e.g. while standing still.
# Differences under 5% are marked '~' (noise, as docs/findings.md counts them).
param(
    [Parameter(Mandatory, Position = 0)][string]$Run1,
    [Parameter(Position = 1)][string]$Run2,
    [string]$From1, [string]$To1, [string]$From2, [string]$To2,
    [int]$MinDraws = 500,
    [switch]$WithLoading   # also frames while pipelines are being made
)
$inv = [Globalization.CultureInfo]::InvariantCulture

function Get-Median([double[]]$v) {
    if (-not $v -or $v.Count -eq 0) { return $null }
    $s = $v | Sort-Object
    $s[[int][Math]::Floor(($s.Count - 1) / 2)]
}
function Get-P95([double[]]$v) {
    if (-not $v -or $v.Count -eq 0) { return $null }
    $s = $v | Sort-Object
    $s[[int][Math]::Floor(($s.Count - 1) * 0.95)]
}

# The log's times are UTC; -From/-To are local.
function ConvertTo-UtcStamp([string]$run, [string]$hhmmss) {
    if (-not $hhmmss) { return $null }
    $day = (Split-Path $run -Leaf).Substring(0, 10)
    $local = [datetime]::ParseExact("$day $hhmmss", 'yyyy-MM-dd HH:mm:ss', $inv)
    $local.ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ss')
}

function Measure-Run([string]$run, [string]$from, [string]$to) {
    $log = Join-Path $run 'victory.log'
    if (-not (Test-Path $log)) { throw "No $log" }
    $f = ConvertTo-UtcStamp $run $from
    $t = ConvertTo-UtcStamp $run $to
    # (Shared: the log of a run that still goes on is open for writing.)
    $stream = [IO.File]::Open((Resolve-Path $log), 'Open', 'Read', 'ReadWrite')
    $reader = New-Object IO.StreamReader($stream)
    $all = New-Object System.Collections.Generic.List[string]
    try { while ($null -ne ($line = $reader.ReadLine())) { $all.Add($line) } } finally { $reader.Dispose() }
    $lines = $all | Where-Object {
        $_.Length -gt 19 -and $_[4] -eq '-' -and (-not $f -or $_.Substring(0, 19) -ge $f) -and (-not $t -or $_.Substring(0, 19) -le $t)
    }
    $frames = New-Object System.Collections.Generic.List[object]
    $series = @{}
    function Add([string]$k, [double]$x) { if (-not $series.ContainsKey($k)) { $series[$k] = New-Object System.Collections.Generic.List[double] }; $series[$k].Add($x) }
    $mem = @()
    $world = $false
    foreach ($l in $lines) {
        if ($l -match ' ([\d.]+) fps, ([\d.]+) ms/frame \(([\d.]+) preparing.*?; ([\d.]+) on the GPU; ([\d.]+) copying back.*?(\d+) draws/frame, dropped (\d+) without a host pipeline \((\d+) being made\) and (\d+) indirect') {
            $draws = [int]$Matches[6]; $making = [int]$Matches[8]
            $world = $draws -ge $MinDraws -and ($WithLoading -or $making -eq 0)
            if ($world) {
                $frames.Add([pscustomobject]@{
                    ms = [double]::Parse($Matches[2], $inv); prep = [double]::Parse($Matches[3], $inv)
                    gpu = [double]::Parse($Matches[4], $inv); back = [double]::Parse($Matches[5], $inv)
                    draws = $draws; dropped = [int]$Matches[7]; indirect = [int]$Matches[9]
                })
            }
            continue
        }
        if (-not $world) { continue }   # the breakdown lines that follow a world frame line
        if ($l -match 'list calls translated by threads of ours per frame \(VICTORY_THIN\): ([\d.]+) in ([\d.]+) ms') { Add 'calls' ([double]::Parse($Matches[1], $inv)); Add 'calls_ms' ([double]::Parse($Matches[2], $inv)) }
        elseif ($l -match "the pass over the heap's views per frame: ([\d.]+) ms looking at slots.*?([\d.]+) ms waited for at the lists' close") { Add 'heap_pass' ([double]::Parse($Matches[1], $inv)); Add 'heap_wait' ([double]::Parse($Matches[2], $inv)) }
        elseif ($l -match "the card about (\d+)% busy.*?the submitting thread stood waiting for the card ([\d.]+) ms") { Add 'card_busy' ([double]$Matches[1]); Add 'submit_wait' ([double]::Parse($Matches[2], $inv)) }
        elseif ($l -match 'that thread worked ([\d.]+) ms; threads of the title waited [\d.]+ ms for room in the line, ([\d.]+) ms at presents') { Add 'submit_work' ([double]::Parse($Matches[1], $inv)); Add 'present_wait' ([double]::Parse($Matches[2], $inv)) }
        elseif ($l -match 'renderer port 2 \(VICTORY_PORT_DESCRIPTORS=1\) per frame: .*?fallback: [\d.]+ pages looked at whole, ([\d.]+) view records no store told of') { Add 'p2_missed' ([double]::Parse($Matches[1], $inv)) }
        elseif ($l -match 'dynamic slots: (\d+) tables asked') { Add 'tables' ([double]$Matches[1]) }
        elseif ($l -match 'copied as before: (\d+) not in place, (\d+) not on 16 bytes') { Add 'cb_copied' ([double]$Matches[1] + [double]$Matches[2]) }
    }
    # Totals that only grow: their rate over the window.
    foreach ($l in $lines) {
        if ($l -match '^(\S+)Z .*copystat: memory: (\d+) MB private.*?made so far: (\d+) upload buffers [\d.]+ MB, (\d+) shared buffers') {
            $mem += [pscustomobject]@{ at = [datetime]::Parse($Matches[1], $inv); private = [double]$Matches[2]; shared = [double]$Matches[4] }
        }
    }
    $tex = @()
    foreach ($l in $lines) {
        if ($l -match '^(\S+)Z .*memory of textures: .*? (\d+) let go \d+ MB and (\d+) made again .*?passes that made none for lack of room: (\d+)') {
            $tex += [pscustomobject]@{ at = [datetime]::Parse($Matches[1], $inv); letgo = [double]$Matches[2]; again = [double]$Matches[3]; noroom = [double]$Matches[4] }
        }
    }
    # Waits for new memory (crate::host::resident and ::mapped): count and ms, per second.
    $waits = @{ resident = @(); mapped = @() }
    foreach ($l in $lines) {
        if ($l -match '^(\S+)Z .*new memory waited for \(VICTORY_WAIT_RESIDENT=0: not\), since the start: (\d+) times, ([\d.]+) ms') {
            $waits.resident += [pscustomobject]@{ at = [datetime]::Parse($Matches[1], $inv); n = [double]$Matches[2]; ms = [double]::Parse($Matches[3], $inv) }
        } elseif ($l -match '^(\S+)Z .*new card memory waited for until it is mapped .*?since the start: (\d+) times, ([\d.]+) ms') {
            $waits.mapped += [pscustomobject]@{ at = [datetime]::Parse($Matches[1], $inv); n = [double]$Matches[2]; ms = [double]::Parse($Matches[3], $inv) }
        }
    }
    # How late textures are shown (crate::texlate; totals since the start): count and mean over the window,
    # from the first and the last line in it.
    $shown = @()
    foreach ($l in $lines) {
        if ($l -match '^(\S+)Z .*textures shown, since the start.*?memory there: (\d+), mean (\d+) ms.*?after waiting for memory: (\d+), mean (\d+) ms.*?last look that found the memory away to the upload: (\d+), mean (\d+) ms') {
            $row = [pscustomobject]@{ ready = [double]$Matches[2]; ready_ms = [double]$Matches[3]; waited = [double]$Matches[4]; waited_ms = [double]$Matches[5]; noticed = [double]$Matches[6]; noticed_ms = [double]$Matches[7]; away = 0.0; away_ms = 0.0; behind = 0.0; behind_ms = 0.0 }
            # (Builds from 2026-11-27 on: the wait split in two.)
            if ($l -match 'written to memory found there: (\d+), mean (\d+) ms.*?found there to the upload: (\d+), mean (\d+) ms') {
                $row.away = [double]$Matches[1]; $row.away_ms = [double]$Matches[2]; $row.behind = [double]$Matches[3]; $row.behind_ms = [double]$Matches[4]
            }
            $shown += $row
        }
    }
    $window = { param($n, $mean) if ($shown.Count -eq 0) { return $null }; $a = $shown[0]; $b = $shown[-1]
        if ($shown.Count -ge 2 -and $b.$n -gt $a.$n) { ($b.$n * $b.$mean - $a.$n * $a.$mean) / ($b.$n - $a.$n) } elseif ($b.$n -gt 0) { $b.$mean } }
    $rate = { param($rows, $field, $per) if ($rows.Count -lt 2) { return $null }; $a = $rows[0]; $b = $rows[-1]; $s = ($b.at - $a.at).TotalSeconds; if ($s -le 0) { return $null }; ($b.$field - $a.$field) / $s * $per }
    $stats = Import-Csv (Join-Path $run 'stats.csv') -ErrorAction SilentlyContinue
    if ($from -or $to) { $stats = $stats | Where-Object { (-not $from -or $_.time -ge $from) -and (-not $to -or $_.time -le $to) } }
    $col = { param($name) @($stats | Where-Object { $_.$name -ne '' } | ForEach-Object { [double]::Parse($_.$name, $inv) }) }
    $out = [ordered]@{
        'world frames'                     = $frames.Count
        'ms/frame median'                  = Get-Median $frames.ms
        'ms/frame p95'                     = Get-P95 $frames.ms
        'fps (from median)'                = $(if ($frames.Count) { 1000 / (Get-Median $frames.ms) })
        'preparing ms'                     = Get-Median $frames.prep
        'on the GPU ms (non-zero)'         = Get-Median @($frames.gpu | Where-Object { $_ -gt 0 })
        'copying back ms'                  = Get-Median $frames.back
        'draws/frame'                      = Get-Median $frames.draws
        'dropped/frame'                    = Get-Median $frames.dropped
        'list calls/frame'                 = Get-Median $series['calls']
        'list calls ms (all threads)'      = Get-Median $series['calls_ms']
        'heap pass ms'                     = Get-Median $series['heap_pass']
        'heap pass waited ms'              = Get-Median $series['heap_wait']
        'card busy %'                      = Get-Median $series['card_busy']
        'submit thread works ms'           = Get-Median $series['submit_work']
        'submit thread waits on card ms'   = Get-Median $series['submit_wait']
        'title waits at present ms'        = Get-Median $series['present_wait']
        'port 2 missed records/frame'      = Get-Median $series['p2_missed']
        'tables/frame'                     = Get-Median $series['tables']
        'constant buffers copied/frame'    = Get-Median $series['cb_copied']
        'shared buffers made/s'            = & $rate $mem 'shared' 1
        'residency waits/s'                = & $rate $waits.resident 'n' 1
        'residency waited ms/s'            = & $rate $waits.resident 'ms' 1
        'mapping waits/s'                  = & $rate $waits.mapped 'n' 1
        'mapping waited ms/s'              = & $rate $waits.mapped 'ms' 1
        'textures let go/min'              = & $rate $tex 'letgo' 60
        'textures made again/min'          = & $rate $tex 'again' 60
        'passes without room/min'          = & $rate $tex 'noroom' 60
        'texture shown, memory there, ms'  = & $window 'ready' 'ready_ms'
        'texture shown after waiting, ms'  = & $window 'waited' 'waited_ms'
        'memory noticed late by, ms'       = & $window 'noticed' 'noticed_ms'
        'waited: memory away, ms'          = & $window 'away' 'away_ms'
        'waited: memory there to upload, ms' = & $window 'behind' 'behind_ms'
        'private GB (median)'              = Get-Median (& $col 'private_gb')
        'commit used GB (median)'          = Get-Median (& $col 'commit_used_gb')
        'RAM free GB (median)'             = Get-Median (& $col 'ram_free_gb')
        'process CPU % (median)'           = Get-Median (& $col 'cpu_percent')
        'VRAM MB (median)'                 = Get-Median (& $col 'vram_used_mb')
    }
    $out
}

$a = Measure-Run $Run1 $From1 $To1
$b = if ($Run2) { Measure-Run $Run2 $From2 $To2 }
$name1 = Split-Path $Run1 -Leaf
$name2 = if ($Run2) { Split-Path $Run2 -Leaf }
$fmt = { param($x) if ($null -eq $x) { '-' } else { ([double]$x).ToString('0.##', $inv) } }
"{0,-34} {1,22} {2,22} {3,9}" -f '', $name1, $name2, $(if ($Run2) { 'change' } else { '' })
foreach ($k in $a.Keys) {
    $x = $a[$k]; $y = if ($b) { $b[$k] }
    $d = ''
    if ($null -ne $x -and $null -ne $y -and [double]$x -ne 0) {
        $p = ([double]$y - [double]$x) / [Math]::Abs([double]$x) * 100
        $d = $(if ([Math]::Abs($p) -lt 5) { '~' } else { '' }) + $p.ToString('+0;-0', $inv) + '%'
    }
    "{0,-34} {1,22} {2,22} {3,9}" -f $k, (& $fmt $x), (& $fmt $y), $d
}
