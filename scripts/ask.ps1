# Asks a run that goes on for something now (diagnostics builds; apps/victory/src/run.rs `asks`):
#   scripts\ask.ps1 memory          the memory lines and the memory map in the log ("asked: memory")
#   scripts\ask.ps1 stacks          every thread's stack, in the run's stdout.log
#   scripts\ask.ps1 profile 20      the busiest threads sampled for 20 s (10 unless given) into ask\profile-<n>.txt
#   scripts\ask.ps1 capture         the next frame's picture and ops (and targets with VICTORY_DUMP_TARGETS=1)
# The newest run under out\runs unless -Run names one; scripts\watch-run.ps1 -LiveSeconds reports the answers.
param(
    [Parameter(Mandatory, Position = 0)][ValidateSet('memory', 'stacks', 'profile', 'capture')][string]$What,
    [Parameter(Position = 1)][double]$Seconds = 10,
    [string]$Run
)
$runs = Join-Path (Split-Path $PSScriptRoot) 'out\runs'
if (-not $Run) { $Run = (Get-ChildItem $runs -Directory | Sort-Object Name | Select-Object -Last 1).FullName }
if (-not $Run -or -not (Test-Path $Run)) { throw 'No run under out\runs.' }
if (Test-Path (Join-Path $Run 'summary.txt')) { throw "$Run has ended (it has its summary.txt)." }
$settings = Get-Content (Join-Path $Run 'settings.txt') -ErrorAction SilentlyContinue
if ($What -eq 'capture') {
    if (-not ($settings -match 'VICTORY_CAPTURE_TRIGGER=1')) { throw "$Run was started without VICTORY_CAPTURE_TRIGGER=1." }
    New-Item -ItemType File -Force (Join-Path $Run 'frames\capture-next') | Out-Null
} else {
    if (-not ($settings -match 'VICTORY_ASK_DIR=')) { throw "$Run was started without VICTORY_ASK_DIR (an older play-logged.ps1)." }
    $dir = Join-Path $Run 'ask'
    New-Item -ItemType Directory -Force $dir | Out-Null
    # Written whole under a name the run passes over, then renamed: it never reads half of it.
    $part = Join-Path $dir "$What.part"
    Set-Content -Path $part -Value $(if ($What -eq 'profile') { $Seconds.ToString([Globalization.CultureInfo]::InvariantCulture) } else { '' }) -Encoding ascii
    Move-Item -Force $part (Join-Path $dir $What)
}
Write-Output "asked $What of $(Split-Path $Run -Leaf)"
