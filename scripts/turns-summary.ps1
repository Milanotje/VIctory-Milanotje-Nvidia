# Groups a run's frame lines by the phases of VICTORY_CARD_AWAKE=turns (20 s on, 20 s off).
#   scripts\turns-summary.ps1 out\runs\<run> -From 01:50:08 -To 02:00:08   (local times, as when standing still)
# A frame line counts when the five seconds it covers lie in one phase. "paired" sets each phase against the
# mean of its two neighbours of the other side, so that drift in the scene counts less.
param(
    [Parameter(Mandatory, Position = 0)][string]$Run,
    [Parameter(Mandatory)][string]$From,
    [Parameter(Mandatory)][string]$To
)
$inv = [Globalization.CultureInfo]::InvariantCulture
$log = Join-Path $Run 'victory.log'
# The log's times are UTC; -From/-To are local, on the run's day.
$day = [datetime]::ParseExact((Split-Path $Run -Leaf).Substring(0, 10), 'yyyy-MM-dd', $inv)
function ConvertTo-Utc([string]$hhmmss) {
    $local = $day.Add([timespan]::Parse($hhmmss, $inv))
    if ($local.TimeOfDay -lt [timespan]'06:00:00' -and (Split-Path $Run -Leaf).Substring(11, 2) -gt '12') { $local = $local.AddDays(1) }
    [DateTime]::SpecifyKind($local, 'Local').ToUniversalTime()
}
function Get-Median([double[]]$v) {
    if (-not $v -or $v.Count -eq 0) { return 0 }
    $s = $v | Sort-Object
    if ($s.Count % 2) { $s[($s.Count - 1) / 2] } else { ($s[$s.Count / 2 - 1] + $s[$s.Count / 2]) / 2 }
}
$from = ConvertTo-Utc $From
$to = ConvertTo-Utc $To
$phases = [Collections.Generic.List[object]]::new()   # @{ At; On; Sum; N }
$lines = @{ $true = [Collections.Generic.List[double]]::new(); $false = [Collections.Generic.List[double]]::new() }
foreach ($l in [IO.File]::ReadLines($log)) {
    if ($l.Length -lt 27) { continue }
    if ($l -match 'kept awake, by turns on=(true|false)') {
        $phases.Add(@{ At = [datetime]::Parse($l.Substring(0, 27), $inv, 'AdjustToUniversal'); On = $Matches[1] -eq 'true'; Sum = 0.0; N = 0 })
        continue
    }
    if ($l -notmatch 'victory_gpu::host: [\d.]+ fps, ([\d.]+) ms/frame.*?\), (\d+) draws/frame') { continue }
    $ms = [double]::Parse($Matches[1], $inv); $draws = [int]$Matches[2]
    $at = [datetime]::Parse($l.Substring(0, 27), $inv, 'AdjustToUniversal')
    if ($at -lt $from -or $at -gt $to -or $draws -lt 500 -or $phases.Count -eq 0) { continue }
    $phase = $null
    for ($i = $phases.Count - 1; $i -ge 0; $i--) { if ($phases[$i].At -le $at) { $phase = $phases[$i]; break } }
    if (-not $phase -or $phase.At -gt $at.AddSeconds(-5.3)) { continue }
    $lines[$phase.On].Add($ms); $phase.Sum += $ms; $phase.N++
}
foreach ($on in $false, $true) {
    $v = $lines[$on]
    $mean = if ($v.Count) { ($v | Measure-Object -Average).Average } else { 0 }
    '{0}: {1} frame lines, median {2:N1} ms, mean {3:N1} ms' -f ($(if ($on) { 'awake ON ' } else { 'awake OFF' })), $v.Count, (Get-Median $v), $mean
}
$diffs = [Collections.Generic.List[double]]::new()
for ($i = 1; $i -lt $phases.Count - 1; $i++) {
    $a = $phases[$i - 1]; $p = $phases[$i]; $b = $phases[$i + 1]
    if (-not ($p.N -and $a.N -and $b.N)) { continue }
    $me = $p.Sum / $p.N; $nb = ($a.Sum / $a.N + $b.Sum / $b.N) / 2
    $diffs.Add($(if ($p.On) { $me - $nb } else { $nb - $me }))   # ON minus OFF
}
'paired (ON minus OFF, ms): median {0:N1} over {1} phases; OFF faster in {2} of them' -f (Get-Median $diffs), $diffs.Count, @($diffs | Where-Object { $_ -gt 0 }).Count
