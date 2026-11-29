# A window to choose the run's options before the start, on top of scripts\play-logged.ps1 (which it starts,
# with everything that script writes down), and to prepare the shaders and pipelines ahead of a run.
# The choices are remembered in %LOCALAPPDATA%\victory\launcher.json.
#   scripts\launcher.cmd                      the window, by double-click
#   scripts\launcher.ps1                      the window, then the run
#   scripts\launcher.ps1 -NoGui               no window: the remembered choices, changed by any option below
#   scripts\launcher.ps1 -NoGui -PrintCommand only print what it would run
#   scripts\launcher.ps1 -NoGui -PrepareOnly -TranslateShaders -Pipelines all
#                                             translate the shaders and make the pipelines, no run
# Every choice of the window is an option here too, so a start script can skip the window, e.g.
#   powershell -NoProfile -ExecutionPolicy Bypass -File scripts\launcher.ps1 -NoGui -Exe C:\Games\x\game.exe -Upscaler dlss
# -Exe               the title's executable (your own copy)
# -Console           series-s (1080p output, less memory) or series-x
# -Resolution        auto, or the output size: 1280x720, 1664x936, 1920x1080, 2560x1440, 3840x2160 (VICTORY_OUTPUT)
# -RenderScale       auto, or 0.5 to 1.0: the render size over the output (Series X only; VICTORY_RENDER_SCALE)
# -Upscaler          auto (DLSS when NVIDIA's Streamline files are there), title, dlss, or fsr4k (Series X, 4K)
# -DlssPreset        default, e, f, j, k, l, m (VICTORY_DLSS_PRESET)     -Fsr4KMode  quality, balanced, performance
# -RayTracing        the title's ray-traced indirect light (VICTORY_BVH_BUILDER; about a third slower), with
#                    the builder's compacted sizes copied once their list has run (VICTORY_BVH_SIZE_COPY)
# -FpsCap            title (its own), none, or frames a second: 30, 40, 60, ... (VICTORY_FRAME_INTERVAL_MS)
# -TextureMax        profile (the card's profile), or the largest texture side: 256, 512, 1024, 2048, 4096
# -Renderer          fast (the default), noports (without the renderer patches) or safe (without the newer ways)
# -TranslateShaders  translate every shader into the cache first (victory shaders, a few minutes; needed once per
#                    translator version: the window ticks it when the cache is not known to be current)
# -Pipelines         used (the default: what earlier runs drew with, quick), all (every pipeline the title ever
#                    made, long the first time) or none: made before the start (victory warm)
# -Fullscreen -MouseCapture -ImeEnglish -InvertY -Panel -TextureStore -AllocSites
#                    each on; off as -Panel:$false in a PowerShell window (-AllocSites: memory by call site)
# -VramHeadroom      MB of the card's budget left free for other programs: 0, 256, 512 (the default), 1024, 1536,
#                    2048 (VICTORY_VRAM_HEADROOM_MB; more is fewer textures on the card at once)
# -WindowKb          the grid of copies of title memory, in KiB: 4096 (the default), 1024, 256 (VICTORY_WINDOW_KB);
#                    -WindowTails cuts those of asks without a length at the ask too (VICTORY_WINDOW_TAILS)
# -Extra             other settings, 'VICTORY_A=1; VICTORY_B=2'
# -Save              remember the choices of this command line (the window remembers by itself)
param(
    [switch]$NoGui,
    [switch]$PrintCommand,
    [switch]$PrepareOnly,
    [switch]$Save,
    [string]$Exe,
    [ValidateSet('series-s', 'series-x')][string]$Console,
    [ValidateSet('auto', '1280x720', '1664x936', '1920x1080', '2560x1440', '3840x2160')][string]$Resolution,
    [string]$RenderScale,
    [ValidateSet('auto', 'title', 'dlss', 'fsr4k')][string]$Upscaler,
    [ValidateSet('default', 'e', 'f', 'j', 'k', 'l', 'm')][string]$DlssPreset,
    [ValidateSet('quality', 'balanced', 'performance')][string]$Fsr4KMode,
    [switch]$RayTracing,
    [string]$FpsCap,
    [ValidateSet('profile', '256', '512', '1024', '2048', '4096')][string]$TextureMax,
    [ValidateSet('fast', 'noports', 'safe')][string]$Renderer,
    [switch]$TranslateShaders,
    [ValidateSet('used', 'all', 'none')][string]$Pipelines,
    [switch]$Fullscreen,
    [switch]$MouseCapture,
    [switch]$ImeEnglish,
    [switch]$InvertY,
    [switch]$Panel,
    [switch]$TextureStore,
    [switch]$AllocSites,
    [ValidateSet('0', '256', '512', '1024', '1536', '2048')][string]$VramHeadroom,
    [ValidateSet('4096', '1024', '256')][string]$WindowKb,
    [switch]$WindowTails,
    [string]$Extra
)
# (No $ErrorActionPreference = 'Stop' here: play-logged.ps1 would inherit it, and its `victory warm 2>&1`
# would end at the first line the program writes to stderr.)
$inv = [Globalization.CultureInfo]::InvariantCulture
$root = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$playLogged = Join-Path $PSScriptRoot 'play-logged.ps1'
$victory = Join-Path $root 'target\diag\victory.exe'
$store = Join-Path $env:LOCALAPPDATA 'victory\launcher.json'
$stateFile = Join-Path $env:LOCALAPPDATA 'victory\launcher-state.json'
$streamline = Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'streamline'

$choices = [ordered]@{
    Exe = ''; Console = 'series-s'; Resolution = 'auto'; RenderScale = 'auto'; Upscaler = 'auto'; DlssPreset = 'default'
    Fsr4KMode = 'quality'; RayTracing = $false; FpsCap = 'title'; TextureMax = 'profile'; Renderer = 'fast'
    Pipelines = 'used'; Fullscreen = $false; MouseCapture = $false; ImeEnglish = $false; InvertY = $false; Panel = $true
    TextureStore = $false; AllocSites = $false; VramHeadroom = '512'; WindowKb = '4096'; WindowTails = $false; Extra = ''
}
# Remembered choices, then this command line's.
if (Test-Path $store) {
    try {
        $saved = Get-Content $store -Raw -ErrorAction Stop | ConvertFrom-Json -ErrorAction Stop
        foreach ($p in $saved.PSObject.Properties) { if ($choices.Contains($p.Name)) { $choices[$p.Name] = $p.Value } }
    } catch { Write-Host "Ignoring $store ($($_.Exception.Message))." -ForegroundColor Yellow }
}
foreach ($k in @($choices.Keys)) {
    if ($PSBoundParameters.ContainsKey($k)) {
        $v = $PSBoundParameters[$k]
        $choices[$k] = if ($v -is [System.Management.Automation.SwitchParameter]) { $v.IsPresent } else { "$v" }
    }
}

# A path setting of victory.toml (the repository's, as the tools read it) or its environment variable.
function Get-ConfigPath($key, $variable) {
    $fromEnv = [Environment]::GetEnvironmentVariable($variable)
    if ($fromEnv) { return $fromEnv }
    $toml = Join-Path $root 'victory.toml'
    if (Test-Path $toml) {
        foreach ($line in Get-Content $toml) {
            if ($line -match "^\s*$key\s*=\s*['""]([^'""]+)['""]") { return $Matches[1] }
        }
    }
    $null
}

function Get-State {
    if (Test-Path $stateFile) {
        try { return Get-Content $stateFile -Raw -ErrorAction Stop | ConvertFrom-Json -ErrorAction Stop } catch { }
    }
    $null
}

# The translator version of this source tree (TRANSLATOR_VERSION).
function Get-TranslatorVersion {
    $lib = Join-Path $root 'crates\victory-shader\src\lib.rs'
    $m = Select-String -Path $lib -Pattern 'TRANSLATOR_VERSION: u32 = (\d+)' -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($m) { [int]$m.Matches[0].Groups[1].Value } else { $null }
}

# Whether the shader cache is known to hold this translator's translations (from the launcher's own record of
# `victory shaders`; a translation made outside the launcher is not known to it).
function Test-ShadersCurrent {
    $state = Get-State
    $version = Get-TranslatorVersion
    $null -ne $state -and $null -ne $version -and $state.TranslatedVersion -eq $version
}

# What the choices mean for play-logged.ps1: its parameters (Run; More the settings for its -More), the
# preparation before it (Prepare), what is wrong (Problems) and what was changed to fit (Notes).
function ConvertTo-Run($c, [bool]$translate, [bool]$needExe = $true) {
    $more = @{}
    $run = @{ Exe = $c.Exe; Console = $c.Console }
    $problems = @(); $notes = @()
    if ($needExe -and (-not $c.Exe -or -not (Test-Path -LiteralPath $c.Exe -PathType Leaf))) { $problems += "no title executable at '$($c.Exe)'" }
    switch ($c.Upscaler) {
        'title' { $run.NoDlss = $true }
        'dlss' { $run.Dlss = $true }
        'fsr4k' {
            $run.NoDlss = $true; $more.VICTORY_FSR_4K = $c.Fsr4KMode
            if ($c.Console -ne 'series-x') { $run.Console = 'series-x'; $notes += 'FSR 4K needs the Series X profile: series-x is used.' }
        }
    }
    if ($c.Upscaler -in 'auto', 'dlss' -and $c.DlssPreset -ne 'default') { $more.VICTORY_DLSS_PRESET = $c.DlssPreset }
    if ($c.Resolution -ne 'auto') { $more.VICTORY_OUTPUT = $c.Resolution }
    if ($c.RenderScale -ne 'auto') {
        $scale = 0.0
        if (-not [double]::TryParse($c.RenderScale, [Globalization.NumberStyles]::Float, $inv, [ref]$scale) -or $scale -lt 0.5 -or $scale -gt 1.0) {
            $problems += "render scale '$($c.RenderScale)' is not auto or 0.5 to 1.0"
        } elseif ($run.Console -ne 'series-x') {
            $notes += 'The render scale applies to the Series X profile only: left out.'
        } else { $more.VICTORY_RENDER_SCALE = $scale.ToString('0.###', $inv) }
    }
    # The structures' compacted sizes reach the title's copies behind their list (trustno1-coder 655611b6:
    # 84 -> 51 ms a frame with ray tracing on an RTX 5080); answered at the builder's call besides (on with the
    # builder, VICTORY_BVH_SIZE_ANSWER=0 leaves it).
    if ($c.RayTracing) { $more.VICTORY_BVH_BUILDER = '1'; $more.VICTORY_BVH_SIZE_COPY = '1' }
    if ($c.FpsCap -eq 'none') { $more.VICTORY_FRAME_INTERVAL_MS = '0' }
    elseif ($c.FpsCap -match '^\d+$' -and [int]$c.FpsCap -ge 1 -and [int]$c.FpsCap -le 1000) {
        $more.VICTORY_FRAME_INTERVAL_MS = (1000.0 / [int]$c.FpsCap).ToString('0.###', $inv)
    } elseif ($c.FpsCap -ne 'title') { $problems += "fps cap '$($c.FpsCap)' is not title, none or 1 to 1000" }
    if ($c.TextureMax -ne 'profile') { $more.VICTORY_TEXTURE_MAX = $c.TextureMax }
    switch ($c.Renderer) { 'noports' { $run.NoPorts = $true } 'safe' { $run.Safe = $true } }
    if ($c.Fullscreen) { $more.VICTORY_FULLSCREEN = '1' }
    if ($c.MouseCapture) { $more.VICTORY_MOUSE_CAPTURE = '1' }
    if ($c.ImeEnglish) { $more.VICTORY_IME_ENGLISH = '1' }
    if ($c.InvertY) { $more.VICTORY_MOUSE_INVERT_Y = '1' }
    if (-not $c.Panel) { $more.VICTORY_PANEL = '0' }
    if ($c.TextureStore) { $run.TextureStore = $true }
    if ($c.AllocSites) { $more.VICTORY_ALLOC_SITES = '1' }
    if ($c.VramHeadroom -and $c.VramHeadroom -ne '0') { $more.VICTORY_VRAM_HEADROOM_MB = $c.VramHeadroom }
    if ($c.WindowKb -and $c.WindowKb -ne '4096') { $more.VICTORY_WINDOW_KB = $c.WindowKb }
    if ($c.WindowTails) { $more.VICTORY_WINDOW_TAILS = '1' }
    foreach ($pair in ($c.Extra -split '[;\r\n]+' | Where-Object { $_.Trim() })) {
        if ($pair.Trim() -match '^(VICTORY_[A-Z0-9_]+)\s*=\s*(.*)$') { $more[$Matches[1]] = $Matches[2].Trim() }
        else { $problems += "extra setting '$($pair.Trim())' is not VICTORY_NAME=value" }
    }
    # play-logged.ps1 makes the pipelines earlier runs used itself; all of them, or none, are the launcher's.
    $prepare = @()
    if ($translate) { $prepare += 'shaders' }
    if ($c.Pipelines -eq 'all') { $prepare += 'warm' }
    if ($c.Pipelines -ne 'used') { $run.NoWarm = $true }
    if (($prepare.Count -gt 0 -or $c.Pipelines -ne 'none') -and -not (Test-Path $victory)) { $problems += "no ${victory}: build it first (README.md)" }
    $run.More = $more
    [pscustomobject]@{ Run = $run; Prepare = $prepare; Problems = $problems; Notes = $notes }
}

# Translates the shaders and makes the pipelines as asked (`victory shaders`, `victory warm [--used]`), in the
# repository (victory.toml is looked for there). Whether all of it went well.
function Invoke-Prepare([string[]]$steps) {
    Push-Location $root
    try {
        foreach ($step in $steps) {
            $started = Get-Date
            switch ($step) {
                'shaders' {
                    Write-Host 'Translating every shader into the cache (victory shaders; a few minutes)...' -ForegroundColor Cyan
                    & $victory shaders --list (Join-Path $root 'out\shaders-not-translated.txt')
                }
                'warm' {
                    Write-Host 'Making every pipeline the title ever made (victory warm; long the first time, then where it stopped)...' -ForegroundColor Cyan
                    & $victory warm
                }
                'warm-used' {
                    Write-Host 'Making the pipelines earlier runs used (victory warm --used)...' -ForegroundColor Cyan
                    & $victory warm --used
                }
            }
            if ($LASTEXITCODE -ne 0) { Write-Host "victory $step ended with $LASTEXITCODE." -ForegroundColor Red; return $false }
            Write-Host ('  done in {0:N0} s' -f ((Get-Date) - $started).TotalSeconds)
            if ($step -eq 'shaders') {
                New-Item -ItemType Directory -Force (Split-Path $stateFile) | Out-Null
                [pscustomobject]@{
                    TranslatedVersion = Get-TranslatorVersion
                    TranslatedAt = (Get-Date -Format 'yyyy-MM-dd HH:mm')
                    Build = (Get-Item $victory).LastWriteTime.ToString('yyyy-MM-dd HH:mm')
                } | ConvertTo-Json | Set-Content $stateFile -Encoding utf8
            }
        }
        $true
    } finally { Pop-Location }
}

# The command a start script can use instead of the window.
function Format-Command($c, [bool]$translate) {
    $parts = @('scripts\launcher.ps1', '-NoGui')
    if ($translate) { $parts += '-TranslateShaders' }
    foreach ($k in $c.Keys) {
        $v = $c[$k]
        if ($v -is [bool]) { $parts += $(if ($v) { "-$k" } else { "-${k}:`$false" }) }
        elseif ("$v" -ne '') { $parts += "-$k", ("'" + ("$v" -replace "'", "''") + "'") }
    }
    $parts -join ' '
}

function Save-Choices($c) {
    New-Item -ItemType Directory -Force (Split-Path $store) | Out-Null
    $c | ConvertTo-Json | Set-Content $store -Encoding utf8
}

# What the window shows of this PC and of the layer's files: rows of (heading, text, level 0 fine, 1 note,
# 2 warning). The thresholds are play-logged.ps1's.
function Get-Status {
    $rows = New-Object System.Collections.Generic.List[object]
    $smi = (Get-Command nvidia-smi -ErrorAction SilentlyContinue).Source
    $card = (Get-CimInstance Win32_VideoController | Where-Object { $_.Name -match 'NVIDIA|AMD|Radeon|Intel' } | Select-Object -First 1).Name
    if ($smi) {
        $q = ((& $smi --query-gpu=memory.total,memory.used,driver_version --format=csv,noheader,nounits) | Select-Object -First 1) -split ',\s*'
        $rows.Add(@('Card', ('{0}, {1:N0} MB, driver {2}' -f $card, [double]$q[0], $q[2]), 0))
        $used = [double]$q[1]
        $rows.Add(@('VRAM', ('{0:N0} MB already in use by other programs' -f $used), $(if ($used -gt 1024) { 2 } else { 0 })))
    } else { $rows.Add(@('Card', "$card", 0)) }
    $os = Get-CimInstance Win32_OperatingSystem
    $ramFree = $os.FreePhysicalMemory / 1MB; $commitFree = $os.FreeVirtualMemory / 1MB
    $page = ((Get-CimInstance Win32_PageFileUsage | Measure-Object AllocatedBaseSize -Sum).Sum) / 1024
    $rows.Add(@('Memory', ('{0:N0} GB RAM, {1:N1} GB free' -f ($os.TotalVisibleMemorySize / 1MB), $ramFree), $(if ($ramFree -lt 16) { 2 } else { 0 })))
    $rows.Add(@('Commit', ('{0:N1} GB free, page file {1:N0} GB' -f $commitFree, $page), $(if ($commitFree -lt 24 -or $page -lt 32) { 2 } else { 0 })))
    $dlss = Test-Path (Join-Path $streamline 'sl.interposer.dll')
    $rows.Add(@('DLSS', $(if ($dlss) { "Streamline found in $streamline" } else { "no sl.interposer.dll in $streamline" }), $(if ($dlss) { 0 } else { 1 })))
    $ffx = Get-ConfigPath 'fidelityfx_dir' 'VICTORY_FIDELITYFX_DIR'
    $rows.Add(@('FSR 4K', $(if ($ffx) { "FidelityFX in $ffx" } else { 'no fidelityfx_dir in victory.toml' }), $(if ($ffx) { 0 } else { 1 })))
    if (Test-Path $victory) {
        $commit = try { (& git -C $root rev-parse --short HEAD 2>$null) } catch { '' }
        $rows.Add(@('Build', ('victory.exe of {0}{1}' -f (Get-Item $victory).LastWriteTime.ToString('yyyy-MM-dd HH:mm'), $(if ($commit) { ", commit $commit" } else { '' })), 0))
    } else { $rows.Add(@('Build', 'no target\diag\victory.exe: build it first (README.md)', 2)) }
    $version = Get-TranslatorVersion
    $state = Get-State
    if (Test-ShadersCurrent) {
        $rows.Add(@('Shaders', "translator $version, translated $($state.TranslatedAt)", 0))
    } elseif ($state) {
        $rows.Add(@('Shaders', "translated for translator $($state.TranslatedVersion); this build has ${version}: translate them", 2))
    } else { $rows.Add(@('Shaders', "translator $version, not known to be translated: tick it below", 1)) }
    $cache = Get-ConfigPath 'cache_dir' 'VICTORY_CACHE_DIR'
    if (-not $cache) { $cache = Join-Path $env:LOCALAPPDATA 'victory\cache' }
    $pipes = Join-Path $cache 'pipelines'
    $count = { param($f) if (Test-Path $f) { ([IO.File]::ReadLines($f) | Measure-Object).Count } else { 0 } }
    $library = Join-Path $pipes 'host-pipelines.bin'
    $libMb = if (Test-Path $library) { (Get-Item $library).Length / 1MB } else { 0 }
    $rows.Add(@('Pipelines', ('{0:N0} used by runs, {1:N0} made; library {2:N0} MB' -f (& $count (Join-Path $pipes 'early-pipelines.txt')), (& $count (Join-Path $pipes 'warm-done.txt')), $libMb), 0))
    $last = Get-ChildItem (Join-Path $root 'out\runs') -Directory -ErrorAction SilentlyContinue | Sort-Object Name -Descending |
        Where-Object { Test-Path (Join-Path $_.FullName 'summary.txt') } | Select-Object -First 1
    if ($last) {
        $summary = Get-Content (Join-Path $last.FullName 'summary.txt')
        $world = ($summary | Where-Object { $_ -match '^world:' } | Select-Object -First 1) -replace '^world:\s*(median\s*)?', '' -replace ' over .*$', ''
        $peaks = ($summary | Where-Object { $_ -match '^peaks' } | Select-Object -First 1) -replace '^peaks\s*', ''
        $rows.Add(@('Last run', "$($last.Name -replace '_', ' '): $world", 0))
        if ($peaks) { $rows.Add(@('Its peaks', $peaks, 0)) }
    }
    $rows
}

# The window; 'start' if it was closed by Start (the choices then in $c, the translation asked in $ask).
function Show-Window($c, $ask) {
    Add-Type -AssemblyName System.Windows.Forms, System.Drawing
    [System.Windows.Forms.Application]::EnableVisualStyles()
    $font = New-Object System.Drawing.Font('Segoe UI', 9)
    $bold = New-Object System.Drawing.Font('Segoe UI Semibold', 9)
    $green = [System.Drawing.Color]::FromArgb(118, 185, 0)
    $ink = [System.Drawing.Color]::FromArgb(24, 32, 48)
    $levels = @([System.Drawing.Color]::FromArgb(22, 128, 61), [System.Drawing.Color]::FromArgb(181, 110, 0), [System.Drawing.Color]::FromArgb(185, 28, 28))
    $form = New-Object System.Windows.Forms.Form
    $form.Text = 'VIctory launcher'
    $form.StartPosition = 'CenterScreen'
    $form.FormBorderStyle = 'FixedDialog'
    $form.MaximizeBox = $false
    $form.Font = $font
    $form.BackColor = [System.Drawing.Color]::FromArgb(246, 247, 249)
    $tip = New-Object System.Windows.Forms.ToolTip
    $controls = @{}
    $hover = New-Object System.Windows.Forms.Label

    # The header.
    $head = New-Object System.Windows.Forms.Panel
    $head.BackColor = $ink; $head.Location = New-Object System.Drawing.Point(0, 0); $head.Size = New-Object System.Drawing.Size(940, 64)
    $title = New-Object System.Windows.Forms.Label
    $title.Text = 'VIctory'; $title.ForeColor = $green; $title.Font = New-Object System.Drawing.Font('Segoe UI Semibold', 18)
    $title.Location = New-Object System.Drawing.Point(16, 10); $title.AutoSize = $true
    $by = New-Object System.Windows.Forms.Label
    $by.Text = 'by xdgkd'; $by.ForeColor = [System.Drawing.Color]::FromArgb(96, 165, 250); $by.Font = New-Object System.Drawing.Font('Segoe UI Semibold', 10)
    $by.Location = New-Object System.Drawing.Point((16 + $title.PreferredWidth), 24); $by.AutoSize = $true
    $sub = New-Object System.Windows.Forms.Label
    $sub.Text = 'The options of the next run. Hover over an option to read what it does.'
    $sub.ForeColor = [System.Drawing.Color]::FromArgb(203, 213, 225); $sub.AutoSize = $true
    $sub.Location = New-Object System.Drawing.Point((16 + $title.PreferredWidth + $by.PreferredWidth + 24), 25)
    $head.Controls.AddRange(@($title, $by, $sub)); $form.Controls.Add($head)

    $group = {
        param($text, $x, $y, $w, $h)
        $g = New-Object System.Windows.Forms.GroupBox
        $g.Text = $text; $g.Font = $bold; $g.Location = New-Object System.Drawing.Point($x, $y); $g.Size = New-Object System.Drawing.Size($w, $h)
        $form.Controls.Add($g); $g
    }
    # Each option says what it does where the mouse is (the line under the groups) and as a tooltip.
    $explain = {
        param($ctl, $text)
        $ctl.Tag = $text; $tip.SetToolTip($ctl, $text)
        $ctl.Add_MouseEnter({ $hover.Text = $this.Tag })
        $ctl.Add_Enter({ $hover.Text = $this.Tag })
    }
    $choice = {
        param($parent, $name, $text, $y, $items, $help)
        $l = New-Object System.Windows.Forms.Label
        $l.Text = $text; $l.Font = $font; $l.Location = New-Object System.Drawing.Point(12, ($y + 3)); $l.Size = New-Object System.Drawing.Size(170, 20)
        $b = New-Object System.Windows.Forms.ComboBox
        $b.DropDownStyle = 'DropDownList'; $b.Font = $font; $b.Location = New-Object System.Drawing.Point(186, $y); $b.Width = 230
        [void]$b.Items.AddRange([object[]]$items)
        $b.SelectedIndex = [Math]::Max(0, [Array]::IndexOf([object[]]$items, [string]$c[$name]))
        & $explain $b $help; & $explain $l $help
        $parent.Controls.AddRange(@($l, $b)); $controls[$name] = $b
    }
    $check = {
        param($parent, $name, $text, $x, $y, $help, $checked)
        $k = New-Object System.Windows.Forms.CheckBox
        $k.Text = $text; $k.Font = $font; $k.Location = New-Object System.Drawing.Point($x, $y); $k.Width = 205
        $k.Checked = if ($null -ne $checked) { $checked } else { [bool]$c[$name] }
        & $explain $k $help
        $parent.Controls.Add($k); $controls[$name] = $k
    }

    # Left: the title, the picture, window and input.
    $g = & $group 'Title' 16 76 440 62
    $exeBox = New-Object System.Windows.Forms.TextBox
    $exeBox.Font = $font; $exeBox.Location = New-Object System.Drawing.Point(12, 24); $exeBox.Width = 318; $exeBox.Text = $c.Exe
    & $explain $exeBox 'The executable of your own copy of the title (game_scarlett_master.exe).'
    $browse = New-Object System.Windows.Forms.Button
    $browse.Text = 'Browse...'; $browse.Font = $font; $browse.Location = New-Object System.Drawing.Point(338, 22); $browse.Width = 90
    $browse.Add_Click({
        $d = New-Object System.Windows.Forms.OpenFileDialog
        $d.Filter = 'Programs (*.exe)|*.exe'
        if ($exeBox.Text -and (Test-Path -LiteralPath $exeBox.Text)) { $d.InitialDirectory = Split-Path $exeBox.Text }
        if ($d.ShowDialog() -eq 'OK') { $exeBox.Text = $d.FileName }
    })
    $g.Controls.AddRange(@($exeBox, $browse))

    $g = & $group 'Picture' 16 146 440 314
    & $choice $g 'Console' 'Console profile' 24 @('series-s', 'series-x') 'Series S: 1080p output and less memory; the profile everything is measured with. Series X: needed for FSR 4K and the render scale; more memory.'
    & $choice $g 'Resolution' 'Output resolution' 56 @('auto', '1280x720', '1664x936', '1920x1080', '2560x1440', '3840x2160') 'The size the title outputs, one of its own display modes (VICTORY_OUTPUT). auto: 1920x1080. Larger costs frame time and video memory.'
    & $choice $g 'RenderScale' 'Render scale (Series X)' 88 @('auto', '0.5', '0.6', '0.667', '0.75', '0.85', '1.0') 'The render size over the output size for the title''s own upscaler (VICTORY_RENDER_SCALE). auto: 2/3. Lower is faster and blurrier.'
    & $choice $g 'Upscaler' 'Upscaler' 120 @('auto', 'title', 'dlss', 'fsr4k') 'auto: DLSS when NVIDIA''s Streamline files are in Documents\streamline (measured 94.3 -> 86.6 ms). title: the console upscaler. dlss: DLSS, or stop if the files are missing. fsr4k: PC FidelityFX at 3840x2160 (Series X).'
    & $choice $g 'DlssPreset' 'DLSS model preset' 152 @('default', 'e', 'f', 'j', 'k', 'l', 'm') 'Which DLSS model (VICTORY_DLSS_PRESET). default: NVIDIA''s choice.'
    & $choice $g 'Fsr4KMode' 'FSR 4K quality' 184 @('quality', 'balanced', 'performance') 'With the fsr4k upscaler: its quality mode (VICTORY_FSR_4K).'
    & $choice $g 'FpsCap' 'Frame rate cap' 216 @('title', '30', '40', '45', '60', '120', 'none') 'title: the title''s own (30). A number: frames a second. none: no wait at all (VICTORY_FRAME_INTERVAL_MS).'
    & $choice $g 'TextureMax' 'Largest texture side' 248 @('profile', '256', '512', '1024', '2048', '4096') 'profile: what the card''s profile sets (512 on NVIDIA: no textures let go on 8 GB). Larger is sharper and takes more video memory (VICTORY_TEXTURE_MAX).'
    & $check $g 'RayTracing' 'Ray-traced indirect light' 12 282 'The title''s own ray-traced indirect light (VICTORY_BVH_BUILDER=1): lit interiors, about a third slower.'

    $g = & $group 'Window and input' 16 468 440 106
    & $check $g 'Fullscreen' 'Full screen' 12 24 'VICTORY_FULLSCREEN=1: a borderless window over the whole screen.'
    & $check $g 'Panel' 'On-screen panel (F3)' 222 24 'VICTORY_PANEL: frame time, memory and the card''s numbers over the picture; F3 shows and hides it.'
    & $check $g 'MouseCapture' 'Capture the mouse' 12 50 'VICTORY_MOUSE_CAPTURE=1: the mouse stays in the window.'
    & $check $g 'InvertY' 'Invert the mouse''s vertical axis' 222 50 'VICTORY_MOUSE_INVERT_Y=1'
    & $check $g 'ImeEnglish' 'English input method' 12 76 'VICTORY_IME_ENGLISH=1: the keyboard''s input method set to English while the title runs.'

    # Right: this PC and the files, shaders and pipelines, the layer.
    $rows = Get-Status
    $g = & $group 'This PC and the files' 472 76 452 (34 + 22 * $rows.Count)
    $yy = 24
    foreach ($r in $rows) {
        $dot = New-Object System.Windows.Forms.Label
        $dot.Text = [string][char]0x25CF; $dot.ForeColor = $levels[$r[2]]; $dot.Font = $font
        $dot.Location = New-Object System.Drawing.Point(10, $yy); $dot.Size = New-Object System.Drawing.Size(14, 20)
        $h = New-Object System.Windows.Forms.Label
        $h.Text = $r[0]; $h.Font = $bold; $h.Location = New-Object System.Drawing.Point(26, $yy); $h.Size = New-Object System.Drawing.Size(84, 20)
        $t = New-Object System.Windows.Forms.Label
        $t.Text = $r[1]; $t.Font = $font; $t.Location = New-Object System.Drawing.Point(110, $yy); $t.Size = New-Object System.Drawing.Size(336, 20); $t.AutoEllipsis = $true
        & $explain $t $r[1]
        $g.Controls.AddRange(@($dot, $h, $t)); $yy += 22
    }
    $y2 = 76 + 34 + 22 * $rows.Count + 8

    $g = & $group 'Shaders and pipelines' 472 $y2 452 120
    & $check $g 'TranslateShaders' 'Translate every shader first' 12 24 'victory shaders: every shader of the title into the cache, so that no run stops to translate one. A few minutes; needed once per translator version (ticked when the cache is not known to be current).' $ask
    $controls['TranslateShaders'].Width = 420
    & $choice $g 'Pipelines' 'Pipelines before the start' 52 @('used', 'all', 'none') 'victory warm makes the card''s pipelines ahead, so none is made while the title runs. used: those earlier runs drew with (quick). all: every pipeline the title ever made (long the first time, then goes on where it stopped). none: skip.'
    $prep = New-Object System.Windows.Forms.Button
    $prep.Text = 'Prepare now, without starting'; $prep.Font = $font; $prep.Location = New-Object System.Drawing.Point(12, 84); $prep.Size = New-Object System.Drawing.Size(220, 28)
    & $explain $prep 'Translates the shaders (if ticked) and makes the pipelines as chosen, in a window of its own; the title is not started. This window stays open.'
    $g.Controls.Add($prep)
    $y2 += 128

    $g = & $group 'Layer' 472 $y2 452 112
    & $choice $g 'Renderer' 'Renderer' 24 @('fast', 'noports', 'safe') 'fast: the renderer patches on (the measured default). noports: without them. safe: without the newer ways too; the first thing to try when something is wrong.'
    & $check $g 'TextureStore' 'Keep streamed textures' 12 56 'VICTORY_TEXTURE_STORE: the larger levels of streamed textures kept on disk; a texture seen in an earlier run is shown whole at once. The first run fills it.'
    & $check $g 'AllocSites' 'Leak run: memory by call site' 222 56 'VICTORY_ALLOC_SITES=1: every fifth minute the log names where our memory is held and what grew. Slower: for leak runs, not timing runs.'
    $extraLabel = New-Object System.Windows.Forms.Label
    $extraLabel.Text = 'Other settings'; $extraLabel.Font = $font; $extraLabel.Location = New-Object System.Drawing.Point(12, 85); $extraLabel.Size = New-Object System.Drawing.Size(100, 20)
    $extraBox = New-Object System.Windows.Forms.TextBox
    $extraBox.Font = $font; $extraBox.Location = New-Object System.Drawing.Point(112, 82); $extraBox.Width = 328; $extraBox.Text = $c.Extra
    & $explain $extraBox 'More settings for this run, VICTORY_NAME=value separated by ; (for example VICTORY_WINDOW_KB=1024).'
    $g.Controls.AddRange(@($extraLabel, $extraBox))
    $y2 += 120

    # Left, under window and input: memory.
    $g = & $group 'Memory' 16 582 440 112
    & $choice $g 'VramHeadroom' 'Video memory left free (MB)' 24 @('0', '256', '512', '1024', '1536', '2048') 'VICTORY_VRAM_HEADROOM_MB: this much of the card''s budget stays free for other programs (a browser, a recorder), so that opening one does not push textures off the card. More is fewer textures on the card at once: later or blurrier ones, mostly on 8 GB cards.'
    & $choice $g 'WindowKb' 'Copies of title memory (KiB)' 52 @('4096', '1024', '256') 'VICTORY_WINDOW_KB: the grid the host copies of title memory are cut on. Smaller takes less RAM (of 3.2 GB of copies about 1.9 GB was ever asked for); a copy then may be made in more pieces. The NVIDIA profile uses 1024 since run 67 (plan C6); 4096 here leaves that as it is.'
    & $check $g 'WindowTails' 'Cut copies at the ask too' 12 82 'VICTORY_WINDOW_TAILS=1: copies asked for without a length start at the ask instead of the grid cell (2.2 GB of the copies are of such asks). Pays only with a grid under 4096. On in the NVIDIA profile since run 67 (plan C6).'
    $controls['WindowTails'].Width = 420

    $bottom = [Math]::Max(702, $y2)
    $hover.Location = New-Object System.Drawing.Point(16, $bottom); $hover.Size = New-Object System.Drawing.Size(908, 40)
    $hover.ForeColor = [System.Drawing.Color]::FromArgb(51, 65, 85)
    $hover.Text = 'Choose the options and press Start. Every option is also an option of scripts\launcher.ps1 -NoGui: "Copy command" gives the line for a start script.'
    $form.Controls.Add($hover)
    $bottom += 48

    $result = @{ Action = 'close' }
    $read = {
        $c.Exe = $exeBox.Text.Trim().Trim('"'); $c.Extra = $extraBox.Text
        foreach ($k in $controls.Keys) {
            if ($k -eq 'TranslateShaders') { continue }
            $ctl = $controls[$k]
            $c[$k] = if ($ctl -is [System.Windows.Forms.CheckBox]) { $ctl.Checked } else { [string]$ctl.SelectedItem }
        }
        $result.Translate = $controls['TranslateShaders'].Checked
    }
    $prep.Add_Click({
        & $read
        $args2 = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$PSCommandPath`"", '-NoGui', '-PrepareOnly', '-Pipelines', $c.Pipelines)
        if ($result.Translate) { $args2 += '-TranslateShaders' }
        Start-Process powershell -ArgumentList ($args2 + @('-NoExit')) -WorkingDirectory $root
    })
    $buttons = @(
        @('Start', {
            & $read
            $plan = ConvertTo-Run $c $result.Translate
            if ($plan.Problems) { [void][System.Windows.Forms.MessageBox]::Show(($plan.Problems -join "`n"), 'VIctory launcher'); return }
            $result.Action = 'start'; $form.Close()
        }),
        @('Save', { & $read; Save-Choices $c; [void][System.Windows.Forms.MessageBox]::Show("Saved to $store", 'VIctory launcher') }),
        @('Copy command', {
            & $read; $cmd = Format-Command $c $result.Translate; [System.Windows.Forms.Clipboard]::SetText($cmd)
            [void][System.Windows.Forms.MessageBox]::Show("Copied. In a PowerShell window in the repository it starts without this window:`n`n$cmd", 'VIctory launcher')
        }),
        @('Close', { $form.Close() })
    )
    $x = 16
    foreach ($b in $buttons) {
        $button = New-Object System.Windows.Forms.Button
        $button.Text = $b[0]; $button.Location = New-Object System.Drawing.Point($x, $bottom); $button.Size = New-Object System.Drawing.Size(150, 36)
        $button.Add_Click($b[1]); $form.Controls.Add($button); $x += 158
        if ($b[0] -eq 'Start') {
            $form.AcceptButton = $button
            $button.FlatStyle = 'Flat'; $button.BackColor = $green; $button.ForeColor = [System.Drawing.Color]::White
            $button.Font = New-Object System.Drawing.Font('Segoe UI Semibold', 10)
        } else { $button.Font = $font }
    }
    $form.ClientSize = New-Object System.Drawing.Size(940, ($bottom + 52))
    [void]$form.ShowDialog()
    $result
}

# Whether to translate the shaders: as asked on the command line, else when the cache is not known to be current
# (the window's default) or, without the window, only when asked.
$translate = if ($PSBoundParameters.ContainsKey('TranslateShaders')) { $TranslateShaders.IsPresent } else { $false }
if (-not $NoGui -and -not $PrintCommand -and -not $PrepareOnly) {
    $ask = if ($PSBoundParameters.ContainsKey('TranslateShaders')) { $translate } else { -not (Test-ShadersCurrent) }
    $shown = Show-Window $choices $ask
    if ($shown.Action -ne 'start') { exit 0 }
    $translate = [bool]$shown.Translate
    Save-Choices $choices
} elseif ($Save) {
    Save-Choices $choices
}
$plan = ConvertTo-Run $choices $translate (-not $PrepareOnly)
$plan.Notes | ForEach-Object { Write-Host $_ -ForegroundColor Yellow }
if ($plan.Problems) { $plan.Problems | ForEach-Object { Write-Host "Not started: $_" -ForegroundColor Red }; exit 1 }
$run = $plan.Run
$steps = @($plan.Prepare)
if ($PrepareOnly -and $choices.Pipelines -eq 'used') { $steps += 'warm-used' }
if ($PrintCommand) {
    foreach ($s in $steps) {
        Write-Output $(switch ($s) { 'shaders' { 'target\diag\victory.exe shaders' } 'warm' { 'target\diag\victory.exe warm' } 'warm-used' { 'target\diag\victory.exe warm --used' } })
    }
    if (-not $PrepareOnly) {
        $more = ($run.More.Keys | Sort-Object | ForEach-Object { "$_='$($run.More[$_])'" }) -join '; '
        $flags = ($run.Keys | Where-Object { $_ -notin 'Exe', 'Console', 'More' } | Sort-Object | ForEach-Object { "-$_" }) -join ' '
        Write-Output ("scripts\play-logged.ps1 -Exe '{0}' -Console {1} {2} -More @{{{3}}}" -f $run.Exe, $run.Console, $flags, $more)
    }
    exit 0
}
if ($steps.Count -gt 0 -and -not (Invoke-Prepare $steps)) { exit 1 }
if ($PrepareOnly) { Write-Host 'Prepared; nothing started.' -ForegroundColor Green; exit 0 }
Push-Location $root   # victory.toml is looked for here
try { & $playLogged @run } finally { Pop-Location }
