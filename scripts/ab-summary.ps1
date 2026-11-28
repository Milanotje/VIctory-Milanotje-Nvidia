# Sums up the phases of a run with VICTORY_AB=<seconds>,<switch>[,<switch>..] (docs/PLAN-NVIDIA.md, D2):
#   scripts\ab-summary.ps1 out\runs\<run> [-From 21:18:47 -To 21:28:47]
# The layer turns the switches on and off at presents and logs each phase's frame times
# ("A/B phase n bits b on [..]: f frames, mean, median, p90, draws a frame"). Phases with
# fewer than -MinDraws draws a frame (menus, loading) or -MinFrames frames are left out.
# With one switch, each phase is also set against the phase before it (paired: drift in the
# scene counts less); -From/-To (local time, HH:mm:ss) limit it to a window, e.g. standing still.
param(
    [Parameter(Mandatory, Position = 0)][string]$Run,
    [string]$From, [string]$To,
    [int]$MinDraws = 500,
    [int]$MinFrames = 20
)
$inv = [Globalization.CultureInfo]::InvariantCulture

function Get-Median([double[]]$v) {
    if (-not $v -or $v.Count -eq 0) { return $null }
    $s = $v | Sort-Object
    $s[[int][Math]::Floor(($s.Count - 1) / 2)]
}

# The log's times are UTC; -From/-To are local.
function ConvertTo-UtcStamp([string]$hhmmss) {
    if (-not $hhmmss) { return $null }
    $day = (Split-Path $Run -Leaf).Substring(0, 10)
    $local = [datetime]::ParseExact("$day $hhmmss", 'yyyy-MM-dd HH:mm:ss', $inv)
    $local.ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ss')
}

$log = Join-Path $Run 'victory.log'
if (-not (Test-Path $log)) { throw "No $log" }
$f = ConvertTo-UtcStamp $From
$t = ConvertTo-UtcStamp $To
# (Shared: the log of a run that still goes on is open for writing.)
$stream = [IO.File]::Open((Resolve-Path $log), 'Open', 'Read', 'ReadWrite')
$reader = New-Object IO.StreamReader($stream)
$phases = New-Object System.Collections.Generic.List[object]
try {
    while ($null -ne ($l = $reader.ReadLine())) {
        if ($l -notmatch 'A/B phase (\d+) bits (\d+) on \[(.*?)\]: (\d+) frames, mean ([\d.]+) ms, median ([\d.]+), p90 ([\d.]+), (\d+) draws a frame') { continue }
        $at = $l.Substring(0, [Math]::Min(19, $l.Length))
        if (($f -and $at -lt $f) -or ($t -and $at -gt $t)) { continue }
        $phases.Add([pscustomobject]@{
            number = [int]$Matches[1]; bits = [int]$Matches[2]; on = $Matches[3]; frames = [int]$Matches[4]
            mean = [double]::Parse($Matches[5], $inv); median = [double]::Parse($Matches[6], $inv)
            p90 = [double]::Parse($Matches[7], $inv); draws = [int]$Matches[8]
        })
    }
} finally { $reader.Dispose() }

$kept = @($phases | Where-Object { $_.draws -ge $MinDraws -and $_.frames -ge $MinFrames })
if ($kept.Count -eq 0) {
    Write-Output "No A/B phases in the world ($($phases.Count) phases in all; is VICTORY_AB set, see settings.txt?)."
    return
}
Write-Output ("{0}: {1} phases in the world of {2} in all" -f (Split-Path $Run -Leaf), $kept.Count, $phases.Count)
$base = $null
$rows = foreach ($g in ($kept | Group-Object bits | Sort-Object { [int]$_.Name })) {
    $p = @($g.Group)
    $frames = ($p | Measure-Object frames -Sum).Sum
    $mean = ($p | ForEach-Object { $_.mean * $_.frames } | Measure-Object -Sum).Sum / $frames
    $median = Get-Median ($p | ForEach-Object { $_.median })
    if ($null -eq $base) { $base = $median }
    [pscustomobject]@{
        on = if ($p[0].on) { $p[0].on } else { '(none)' }
        phases = $p.Count; frames = $frames
        'median ms' = '{0:N1}' -f $median
        'mean ms' = '{0:N1}' -f $mean
        'p90 ms' = '{0:N1}' -f (Get-Median ($p | ForEach-Object { $_.p90 }))
        'vs first' = if ($median -eq $base) { '' } else { '{0:+0.0;-0.0}%' -f (100 * ($median - $base) / $base) }
        draws = [int](Get-Median ($p | ForEach-Object { [double]$_.draws }))
    }
}
$rows | Format-Table -AutoSize | Out-String -Width 200 | Write-Output

# One switch: each phase against the one before it, when the two are on and off.
$bits = @($kept | ForEach-Object { $_.bits } | Sort-Object -Unique)
if ($bits.Count -eq 2 -and $bits[0] -eq 0) {
    $diffs = New-Object System.Collections.Generic.List[double]
    for ($i = 1; $i -lt $kept.Count; $i++) {
        $a = $kept[$i - 1]; $b = $kept[$i]
        if ($b.number -ne $a.number + 1 -or $a.bits -eq $b.bits) { continue }
        $off = if ($a.bits -eq 0) { $a } else { $b }
        $on = if ($a.bits -eq 0) { $b } else { $a }
        $diffs.Add($on.median - $off.median)
    }
    if ($diffs.Count -gt 0) {
        $d = Get-Median $diffs.ToArray()
        $better = @($diffs | Where-Object { $_ -lt 0 }).Count
        Write-Output ("paired: {0} neighbouring phases, median {1:+0.0;-0.0} ms with [{2}] on; faster in {3} of {0}" -f $diffs.Count, $d, $rows[-1].on, $better)
    }
}
