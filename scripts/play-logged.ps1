# Starts the title at 1080p without ray tracing, with the on-screen panel on, and writes
# everything down: the layer's log, a stats line every two seconds, a few pictures.
#   scripts\play-logged.ps1 -Exe <path of your own copy's executable>
# -Safe      without the newer, faster ways and without the renderer patches
# -NoPorts   the newer ways, but without the renderer patches (VICTORY_PORT_...)
# -Console   series-s (the default: 1080p output, less memory) or series-x (with VICTORY_OUTPUT=1920x1080)
# -More      other settings: -More @{VICTORY_FRAME_INTERVAL_MS='16.667'}
# -Profile   <from>,<to>: sample the busiest threads' stacks between those seconds after the start
#            (VICTORY_PROFILE, crates/victory-loader/src/profile.rs) into profile.txt
# -NoCardProfile  leave out the settings this PC's card gets (docs/PLAN-NVIDIA.md, D3)
# -CaptureWorld   also saves pictures through the world's first minutes (every 8th frame, VICTORY_CAPTURE_WORLD):
#                 to compare a cutscene between runs; costs some time a frame, so not for timing runs
# -Dlss           DLSS in place of the title's upscaler (VICTORY_DLSS=1), with NVIDIA's Streamline files from
#                 -StreamlineDir (default Documents\streamline; docs/PLAN-NVIDIA.md, A5). The NVIDIA profile
#                 turns it on by itself when the files are there; -NoDlss leaves it off (the baseline).
# -TextureStore   keeps the larger levels of streamed textures between runs (VICTORY_TEXTURE_STORE, in
#                 %LOCALAPPDATA%\victory\texstore, at most 512 MB of them in memory): a texture seen in an earlier
#                 run is shown whole at once. The first run fills it.
# -NoWarm         skip `victory warm --used` before the start (it makes the pipelines earlier runs used, so that
#                 none is made while the title runs; quick when they are all made already)
# Before the start it checks memory and warns (it does not stop) when the run is likely to run short.
# Each run gets a folder of its own under out\runs\ (git-ignored):
#   victory.log   what the layer says (frame-rate lines, warnings, errors)
#   stdout.log    what it prints while loading
#   stats.csv     every two seconds: fps, memory, card memory, card load, temperature
#   settings.txt  the PC and the switches of this run
#   summary.txt   written when the title ends
#   frames\       presented frames whose number is a power of two, half size
#   ask\          what scripts\ask.ps1 asks for while the title runs, and the profiles it made
# Run it from a normal window, not as administrator. F3 shows and hides the panel.
param(
    [Parameter(Mandatory)][string]$Exe,
    [switch]$Safe,
    [switch]$NoPorts,
    [ValidateSet('series-s', 'series-x')][string]$Console = 'series-s',
    [hashtable]$More = @{},
    [string]$Profile,
    [switch]$NoCardProfile,
    [switch]$CaptureWorld,
    [switch]$Dlss,
    [switch]$NoDlss,
    [string]$StreamlineDir = (Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'streamline'),
    [switch]$TextureStore,
    [switch]$NoWarm
)
$root = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$victory = Join-Path $root 'target\diag\victory.exe'
if (-not (Test-Path $victory)) { Write-Host "No $victory. Build it first (README.md)."; exit 1 }
if (-not (Test-Path $Exe)) { Write-Host "No $Exe."; exit 1 }
$Exe = (Resolve-Path $Exe).Path

$run = Join-Path $root ("out\runs\" + (Get-Date -Format 'yyyy-MM-dd_HH-mm-ss'))
New-Item -ItemType Directory -Force (Join-Path $run 'frames') | Out-Null

# The settings of scripts\play.ps1 (not VICTORY_CARD_AWAKE since run 66: see there).
$settings = @{
    VICTORY_TEXTURE_NO_WAIT = '1'; VICTORY_RELAY = '2'; VICTORY_WIDE_BACK = '1'; VICTORY_CARD_REHASH_RUNS = '1'
    VICTORY_JOIN_COPIES = '1'; VICTORY_INDIRECT_WINDOW = '1'; VICTORY_RELAY_COPY = '1'; VICTORY_CARD_STEPS = '2'
    VICTORY_INDIRECT_BATCH = '2'; VICTORY_MAP_THREADS = '1'; VICTORY_TITLE_PRIORITIES = '0'
    VICTORY_SHOW_AFTER = '1'; VICTORY_AMBIENT = '0.8'; VICTORY_D3D12_DRED = 'light'
}
if ($Safe) {
    $settings.VICTORY_UNDER_WIDE = '0'; $settings.VICTORY_LAND_ECHO = '0'
} else {
    $settings.VICTORY_THIN = '1'; $settings.VICTORY_JOIN_PARTS = '8'; $settings.VICTORY_UPLOAD_AHEAD = '1'
}
# The renderer patches the README's best figures are of (1, 2, 5, 6 and 7).
if (-not $Safe -and -not $NoPorts) {
    foreach ($k in 'CONSTANTS', 'DESCRIPTORS', 'CBV', 'GUARD', 'JOURNAL') { $settings["VICTORY_PORT_$k"] = '1' }
}
# 1080p on the Series X profile is asked of the title; the Series S profile has it by itself.
if ($Console -eq 'series-x') { $settings.VICTORY_OUTPUT = '1920x1080' }
# The panel of live numbers, the pipelines written down for `victory warm --used`, pictures.
$settings.VICTORY_PANEL = '1'
$settings.VICTORY_PIPELINE_BOOK = '1'
$settings.VICTORY_CAPTURE = Join-Path $run 'frames'
# What can be asked for while the title runs: scripts\ask.ps1 memory | stacks | profile <s> | capture.
$settings.VICTORY_ASK_DIR = Join-Path $run 'ask'
$settings.VICTORY_CAPTURE_TRIGGER = '1'
# Per card (docs/PLAN-NVIDIA.md, D3): settings that measured better on it. Empty until a run shows a gain.
$cardName = (Get-CimInstance Win32_VideoController | Where-Object { $_.Name -match 'NVIDIA|AMD|Radeon|Intel' } | Select-Object -First 1).Name
$cardProfile = @{}
if (-not $NoCardProfile -and $cardName -match 'NVIDIA') {
    # Run 4 against run 3 (RTX 3070, standing still): 249 -> 211 ms a frame, p95 297 -> 237 ms.
    $cardProfile.VICTORY_SHARED_POOL = '1'
    $cardProfile.VICTORY_PIPELINE_SLOW_WORKERS = '5'
    # Run 7 against run 6: no passes without room any more (701 a minute to 0), textures made again
    # 103 to 19 a minute; render targets take about 1.5 GB of the 3 GB kept for them by default.
    $cardProfile.VICTORY_CARD_ROOM_FOR_TARGETS_MB = '1900'
    # Run 8 against run 7: title buffers from 1 MiB (not 16) in the card's memory: 165 -> 100 ms a frame,
    # p95 188 -> 102 ms; the card's own time 110 -> 56 ms (it read them over PCIe before).
    $cardProfile.VICTORY_CARD_BUFFERS_MIN_MB = '1'
    # Run 11 against run 8: textures at most 512 on a side from the start (the layer otherwise lowers its
    # cap only from 92 % of the budget, after the first thousands were made at 1024): 100 -> 97 ms, no
    # texture let go any more (2387 a minute), the card 7.9 -> 7.5 GB, textures load in the cutscene.
    $cardProfile.VICTORY_TEXTURE_MAX = '512'
    # Run 2026-11-27_02-44-04 against run 18 (the texture wait measured once, split): texture slots waiting
    # for their memory are looked at by the frame's time, at least every 0.5 s. Its arrival noticed after
    # 213 instead of 1346 ms, such textures shown after 3.3 instead of 4.0 s, world p95 334 -> 122 ms.
    $cardProfile.VICTORY_TEXTURE_LOOK_MS = '500'
    # Runs 38, 39, 41 against 30, 40, 42 (three a side, alternating): DLSS in place of the title's console
    # upscaler, 94.3 -> 86.6 ms median, p95 about 101 -> 93; no textures let go; the hair much cleaner than
    # with either FSR. On when NVIDIA's Streamline files are in -StreamlineDir (-NoDlss: off).
    if (-not $NoDlss -and (Test-Path (Join-Path $StreamlineDir 'sl.interposer.dll'))) { $Dlss = $true }
    # Run 57 against run 53 (one run, standing still): a submission is cut behind the list whose copy at its
    # place writes what a constant buffer of a later list reads, and the card fills that in front of the rest
    # (plan A4). The two fills no longer wait for flights (25-45 ms a frame before), the submitting thread
    # works 45 instead of 69 ms; the frame the same (85.3 against 84.3 ms, the card sets it), p95 105 -> 93.
    $cardProfile.VICTORY_PLACED_ORDER = '1'
    # Runs 60b, 61, 63 against 57, 62, 64 (three a side, alternating, standing still): the decal heap's
    # defragmentation (CS_DefragHeap_ComputeRelocations, plan A3) left out: 85.1 -> 79.4 ms median, the sides
    # not overlapping; decals as always over some six minutes. Diagnostics builds only (target\diag).
    $cardProfile.VICTORY_SKIP_PIPELINES = '02384a60fda6f2d0'
    # Run 67 against run 66 (ten minutes standing still, all five at once; plan C6, T25): private 23.97 ->
    # 21.56 GB, the working set 22.9 -> 20.6 GB, the PC's free memory 3.9 -> 6.2 GB, the frame no slower
    # (77.7 -> 75.6 ms); the picture fine (the user). Preludes shared from a pool and command allocators taken
    # anew every 30 s (after skornuta/victory-memory-stack), the shared pool's rest 1 s, the window grid 1 MiB
    # with tails cut at the ask, and device-removed data with the faulting address only (-Extra
    # 'VICTORY_D3D12_DRED=light' for the breadcrumbs, when hunting a device loss; 'VICTORY_WINDOW_KB=4096' for
    # the old grid).
    $cardProfile.VICTORY_PRELUDE_POOL = '1'
    $cardProfile.VICTORY_ALLOCATOR_TRIM = '1'
    $cardProfile.VICTORY_SHARED_REST_MS = '1000'
    $cardProfile.VICTORY_WINDOW_KB = '1024'
    $cardProfile.VICTORY_WINDOW_TAILS = '1'
    $cardProfile.VICTORY_D3D12_DRED = 'faults'
    # Runs 72 and 73 against 69 and 70 (ten minutes standing still, with rays; plan C6, T29/T30): a submitted
    # list takes no new host list until its reset, and host lists that ran are reused 8 flights after they
    # landed, not after the objects' 64: host lists alive 1,911 -> about 950, the driver's command memory
    # 3.2-3.4 -> 2.4 GB, private 24.4-24.5 -> 22.2 and 23.0 GB; the frame neither faster nor slower (92.9 and
    # 100.1 ms against 101.8 and 102.9, run 73 with 6 % more draws); the picture fine (the user, run 72).
    $cardProfile.VICTORY_LIST_LAZY = '1'
    $cardProfile.VICTORY_LIST_LAG = '8'
}
foreach ($k in $cardProfile.Keys) { $settings[$k] = $cardProfile[$k] }
if ($CaptureWorld) { $settings.VICTORY_CAPTURE_WORLD = '1' }
if ($Dlss -and -not $NoDlss) {
    if (-not (Test-Path (Join-Path $StreamlineDir 'sl.interposer.dll'))) { Write-Host "No sl.interposer.dll in $StreamlineDir (-StreamlineDir)."; exit 1 }
    $settings.VICTORY_DLSS = '1'
    $settings.VICTORY_STREAMLINE_DIR = $StreamlineDir
}
if ($TextureStore) {
    $settings.VICTORY_TEXTURE_STORE = Join-Path $env:LOCALAPPDATA 'victory\texstore'
    $settings.VICTORY_TEXTURE_STORE_KEPT_MB = '512'
}
if ($Profile) {
    $parts = $Profile -split ','
    if ($parts.Count -ne 2) { Write-Host "-Profile wants <from>,<to> in seconds, e.g. 600,660"; exit 1 }
    $settings.VICTORY_PROFILE = "$($parts[0]),$($parts[1]),2,$(Join-Path $run 'profile.txt')"
}
foreach ($k in $More.Keys) { $settings[$k] = $More[$k] }

# Memory before the start (docs/PLAN-NVIDIA.md, C6): run 3 reached 41.8 of 41.9 GB of commit.
$os0 = Get-CimInstance Win32_OperatingSystem
$commitFreeGb = $os0.FreeVirtualMemory / 1MB
$ramFreeGb = $os0.FreePhysicalMemory / 1MB
$pageGb = ((Get-CimInstance Win32_PageFileUsage | Measure-Object AllocatedBaseSize -Sum).Sum) / 1024
$warnings = @()
if ($commitFreeGb -lt 24) { $warnings += "only {0:N1} GB of commit is free (the world took about 24 GB): enlarge the page file or close programs" -f $commitFreeGb }
if ($ramFreeGb -lt 16) { $warnings += "only {0:N1} GB of RAM is free (the world took about 22 GB)" -f $ramFreeGb }
if ($pageGb -lt 32) { $warnings += "the page file is {0:N0} GB; 32 GB or more is advised for a 32 GB PC" -f $pageGb }
$smi0 = (Get-Command nvidia-smi -ErrorAction SilentlyContinue).Source
if ($smi0) {
    $vramUsed = [double]((& $smi0 --query-gpu=memory.used --format=csv,noheader,nounits) | Select-Object -First 1)
    if ($vramUsed -gt 1024) { $warnings += "other programs already use {0:N0} MB of the card's memory" -f $vramUsed }
}
if ($warnings) {
    $top = Get-Process | Where-Object { $_.Name -notmatch '^(System|Idle|Memory Compression|Registry)$' } |
        Sort-Object PrivateMemorySize64 -Descending | Select-Object -First 6 |
        ForEach-Object { '{0} {1:N1} GB' -f $_.Name, ($_.PrivateMemorySize64 / 1GB) }
    Write-Host 'Before the start:' -ForegroundColor Yellow
    $warnings | ForEach-Object { Write-Host "  - $_" -ForegroundColor Yellow }
    Write-Host "  Largest programs: $($top -join ', ')" -ForegroundColor Yellow
}

$paths = 'VICTORY_CONFIG', 'VICTORY_GAME_DIR', 'VICTORY_CACHE_DIR', 'VICTORY_DATA_DIR', 'VICTORY_FIDELITYFX_DIR'
foreach ($entry in @(Get-ChildItem Env:VICTORY_* | Where-Object { $_.Name -notin $paths })) { Remove-Item "Env:$($entry.Name)" }
foreach ($k in $settings.Keys) { Set-Item "Env:$k" $settings[$k] }
$env:NO_COLOR = '1'   # a log file without colour codes

$log = Join-Path $run 'victory.log'
$csv = Join-Path $run 'stats.csv'
$smi = (Get-Command nvidia-smi -ErrorAction SilentlyContinue).Source
$cores = [Environment]::ProcessorCount
$os = Get-CimInstance Win32_OperatingSystem
$card = if ($smi) { (& $smi --query-gpu=name,memory.total,driver_version --format=csv,noheader) -join '; ' } else { 'no nvidia-smi' }
@(
    "started   $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')"
    "commit    $(git -C $root rev-parse --short HEAD 2>$null)"
    "title     $Exe"
    "console   $Console"
    "cpu       $((Get-CimInstance Win32_Processor).Name) ($cores threads)"
    "ram       {0:N1} GB, {1:N1} GB free; commit limit {2:N1} GB, {3:N1} GB free" -f (
        ($os.TotalVisibleMemorySize / 1MB), ($os.FreePhysicalMemory / 1MB), ($os.TotalVirtualMemorySize / 1MB), ($os.FreeVirtualMemory / 1MB))
    "card      $card"
    "pagefile  {0:N0} GB" -f $pageGb
    $(if ($warnings) { 'warnings  ' + ($warnings -join '; ') } else { 'warnings  none' })
    'settings'
    ($settings.Keys | Sort-Object | ForEach-Object { "  $_=$($settings[$_])" })
) | Set-Content (Join-Path $run 'settings.txt') -Encoding utf8

$crashes = Join-Path $env:LOCALAPPDATA 'victory\data\crashes.log'
$crashesBefore = if (Test-Path $crashes) { (Get-Item $crashes).Length } else { 0 }

Write-Host "Run folder: $run"
# The pipelines earlier runs used, made before the title starts (none is then made while it runs; a run
# after a translator change otherwise spends minutes making them, run 34).
if (-not $NoWarm) {
    Write-Host 'Making the pipelines earlier runs used (victory warm --used)...'
    & $victory warm --used 2>&1 | Select-Object -Last 2 | ForEach-Object { Write-Host "  $_" }
}
$output = if ($settings.VICTORY_OUTPUT) { $settings.VICTORY_OUTPUT } else { '1920x1080' }
$rays = if ($settings.VICTORY_BVH_BUILDER -eq '1') { 'ray tracing' } else { 'no ray tracing' }
$upscaler = if ($settings.VICTORY_DLSS -eq '1') { 'DLSS' } elseif ($settings.VICTORY_FSR_4K) { "FSR 4K $($settings.VICTORY_FSR_4K)" } else { "the title's upscaler" }
Write-Host "Starting the title ($Console, $output, $upscaler, $rays). Close its window to end the run."
$arguments = @('run', "`"$Exe`"", '--execute', '--console', $Console)
$p = Start-Process -FilePath $victory -ArgumentList $arguments -WorkingDirectory $root -NoNewWindow -PassThru `
    -RedirectStandardOutput (Join-Path $run 'stdout.log') -RedirectStandardError $log
$null = $p.Handle   # so that the exit code can be read afterwards

'time,seconds,fps,frame_ms,cpu_percent,private_gb,working_gb,ram_free_gb,commit_used_gb,commit_limit_gb,gpu_percent,vram_used_mb,gpu_temp_c,gpu_watt' |
    Set-Content $csv -Encoding ascii
$started = Get-Date
$lastCpu = [TimeSpan]::Zero
$lastAt = $started
$peak = @{ private = 0.0; vram = 0.0; temp = 0.0 }
$fpsSeen = New-Object System.Collections.Generic.List[double]
$lastLine = ''
while (-not $p.HasExited) {
    Start-Sleep -Seconds 2
    $p.Refresh()
    if ($p.HasExited) { break }
    $now = Get-Date
    $cpuNow = $p.TotalProcessorTime
    $cpu = 100 * ($cpuNow - $lastCpu).TotalSeconds / (($now - $lastAt).TotalSeconds * $cores)
    $lastCpu = $cpuNow; $lastAt = $now
    $private = $p.PrivateMemorySize64 / 1GB
    $working = $p.WorkingSet64 / 1GB
    $os = Get-CimInstance Win32_OperatingSystem
    $free = $os.FreePhysicalMemory / 1MB
    $commitLimit = $os.TotalVirtualMemorySize / 1MB
    $commitUsed = $commitLimit - $os.FreeVirtualMemory / 1MB
    $gpu = '', '', '', ''
    if ($smi) {
        $gpu = ((& $smi --query-gpu=utilization.gpu,memory.used,temperature.gpu,power.draw --format=csv,noheader,nounits) |
            Select-Object -First 1) -split ',\s*'
    }
    # The newest frame-rate line of the log, if it is a new one.
    $fps = ''; $ms = ''
    $line = Get-Content $log -Tail 80 -ErrorAction SilentlyContinue | Where-Object { $_ -match '[\d.]+ fps, [\d.]+ ms/frame' } | Select-Object -Last 1
    if ($line -and $line -ne $lastLine -and $line -match '([\d.]+) fps, ([\d.]+) ms/frame') {
        $lastLine = $line; $fps = $Matches[1]; $ms = $Matches[2]
        $fpsSeen.Add([double]::Parse($fps, [Globalization.CultureInfo]::InvariantCulture))
    }
    $peak.private = [Math]::Max($peak.private, $private)
    if ($gpu[1]) { $peak.vram = [Math]::Max($peak.vram, [double]$gpu[1]) }
    if ($gpu[2]) { $peak.temp = [Math]::Max($peak.temp, [double]$gpu[2]) }
    $inv = [Globalization.CultureInfo]::InvariantCulture
    $row = @(
        $now.ToString('HH:mm:ss'), [int]($now - $started).TotalSeconds, $fps, $ms, $cpu.ToString('F0', $inv),
        $private.ToString('F2', $inv), $working.ToString('F2', $inv), $free.ToString('F2', $inv),
        $commitUsed.ToString('F1', $inv), $commitLimit.ToString('F1', $inv), $gpu[0], $gpu[1], $gpu[2], $gpu[3]
    ) -join ','
    Add-Content $csv $row -Encoding ascii
    $shownFps = if ($fps) { "$fps fps ($ms ms)" } else { '...' }
    Write-Host ("{0}  {1,-20} CPU {2,3:N0}%  RAM {3,5:N1} GB (free {4,4:N1})  commit {5,4:N1}/{6:N1} GB  card {7,3}% {8,5} MB {9} C" -f
        $now.ToString('HH:mm:ss'), $shownFps, $cpu, $private, $free, $commitUsed, $commitLimit, $gpu[0], $gpu[1], $gpu[2])
}
$p.WaitForExit()
$ended = Get-Date

if ((Test-Path $crashes) -and (Get-Item $crashes).Length -gt $crashesBefore) {
    # Only what this run added.
    $stream = [IO.File]::Open($crashes, 'Open', 'Read', 'ReadWrite')
    try {
        $null = $stream.Seek($crashesBefore, 'Begin')
        $reader = New-Object IO.StreamReader($stream)
        $reader.ReadToEnd() | Set-Content (Join-Path $run 'crashes.log') -Encoding utf8
    } finally { $stream.Dispose() }
}
$warnings = @(Select-String -Path $log -Pattern ' WARN ' -SimpleMatch -ErrorAction SilentlyContinue).Count
$errors = @(Select-String -Path $log -Pattern ' ERROR ' -SimpleMatch -ErrorAction SilentlyContinue).Count
$sorted = @($fpsSeen | Sort-Object)
$fpsText = 'no frame-rate lines'
if ($sorted.Count -gt 0) {
    $fpsText = "median {0:N1}, lowest {1:N1}, highest {2:N1} fps over {3} lines" -f $sorted[[int][Math]::Floor($sorted.Count / 2)], $sorted[0], $sorted[-1], $sorted.Count
}
# The world apart from the menus (frames of 500 draws or more, no pipelines being made): world.txt.
$worldText = 'world: no frames'
try {
    $world = & (Join-Path $PSScriptRoot 'compare-runs.ps1') $run
    $world | Set-Content (Join-Path $run 'world.txt') -Encoding utf8
    $median = $world | Where-Object { $_ -match '^ms/frame median\s+([\d.]+)' } | ForEach-Object { [double]::Parse($Matches[1], [Globalization.CultureInfo]::InvariantCulture) }
    $count = $world | Where-Object { $_ -match '^world frames\s+(\d+)' } | ForEach-Object { $Matches[1] }
    if ($median) { $worldText = 'world: median {0:N1} ms ({1:N1} fps) over {2} frame lines, details in world.txt' -f $median, (1000 / $median), $count }
} catch { $worldText = "world: not measured ($($_.Exception.Message))" }
$summary = @(
    "ended      $($ended.ToString('yyyy-MM-dd HH:mm:ss')) after $([int]($ended - $started).TotalSeconds) s"
    "exit code  $($p.ExitCode) (0x$('{0:X8}' -f $p.ExitCode))"
    "frame rate $fpsText (menus included)"
    $worldText
    "peaks      private memory {0:N1} GB, card memory {1:N0} MB, card {2:N0} C" -f $peak.private, $peak.vram, $peak.temp
    "log        $warnings warnings, $errors errors in victory.log"
    "crashes    $(if (Test-Path (Join-Path $run 'crashes.log')) { 'crashes.log has what this run added' } else { 'none written' })"
)
$summary | Set-Content (Join-Path $run 'summary.txt') -Encoding utf8
Write-Host ''
$summary | ForEach-Object { Write-Host $_ }
Write-Host "Everything of this run: $run"
