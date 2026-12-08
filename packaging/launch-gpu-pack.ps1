# Isolated launcher for larp-gpu-pack (`larp-gpu-pack.exe`).
# Uses its own `cache-gpu-pack\` folder and `logs\play-gpu-pack.log` so the stock
# `cache\` and `bin\larp.exe` remain 100% untouched.
param([switch]$Intro, [switch]$SeriesS, [switch]$CardTimes, [switch]$NoScatter, [switch]$Scatter)
$ErrorActionPreference = 'Stop'
$bin = $PSScriptRoot
$here = Split-Path -Parent $bin

$gameFile = Join-Path $here 'game-dir.txt'
if (-not (Test-Path $gameFile)) { throw 'no game-dir.txt: run configure.cmd first' }
$gameDir = (Get-Content $gameFile -TotalCount 1).Trim()
$title = Join-Path $gameDir 'game_scarlett_master.exe'
if (-not (Test-Path $title)) { throw "no game at ${title}: run configure.cmd again" }

$ini = Join-Path $here 'options.ini'
$opt = @{ frame_rate = '60'; stream_budget = 'default'; recording_threads = 'default'; pipeline_wait_ms = 'default'; prompts = 'xbox'; controls = 'pad' }
if (Test-Path $ini) {
    foreach ($line in Get-Content $ini) {
        $t = ($line -replace '[;#].*$', '').Trim()
        if (-not $t) { continue }
        $k, $v = $t -split '=', 2 | ForEach-Object { $_.Trim().ToLowerInvariant() }
        if ($null -eq $v -or -not $opt.ContainsKey($k)) { throw "${ini}: not an option: $line" }
        $opt[$k] = $v
    }
}
if ($opt['frame_rate'] -notin '30', '40', '60') {
    throw "${ini}: frame_rate is 30, 40 or 60, not $($opt['frame_rate'])"
}
if ($opt['stream_budget'] -notmatch '^(default|[1-9][0-9]{0,6})$') {
    throw "${ini}: stream_budget is default or a number of MB (as 2000), not $($opt['stream_budget'])"
}
if ($opt['recording_threads'] -notin 'default', '5', '6', '7', '8') {
    throw "${ini}: recording_threads is default or 5..8, not $($opt['recording_threads'])"
}
if ($opt['pipeline_wait_ms'] -notmatch '^(default|0|[1-9][0-9]{0,4})$') {
    throw "${ini}: pipeline_wait_ms is default, 0 or a positive number of ms (as 8), not $($opt['pipeline_wait_ms'])"
}
if ($opt['prompts'] -notin 'xbox', 'auto', 'keys', 'playstation') {
    throw "${ini}: prompts is xbox, auto, keys or playstation, not $($opt['prompts'])"
}
if ($opt['controls'] -notin 'pad', 'auto', 'mnk') {
    throw "${ini}: controls is pad, auto or mnk, not $($opt['controls'])"
}

Get-ChildItem env:LARP_* | ForEach-Object { Remove-Item "env:$($_.Name)" }
$env:LARP_CACHE_DIR = Join-Path $here 'cache-gpu-pack'
$env:LARP_DATA_DIR = Join-Path $here 'data'
$env:LARP_FRAME_RATE = $opt['frame_rate']
$env:LARP_DLSS_PATH = Join-Path $bin 'dlss'
$env:LARP_FSR_PATH = Join-Path $bin 'fsr'
if ($opt['recording_threads'] -ne 'default') { $env:LARP_SUBRENDER_WORKERS = $opt['recording_threads'] }
if ($opt['pipeline_wait_ms'] -notin 'default', '0') { $env:LARP_PIPELINE_WAIT_MS = $opt['pipeline_wait_ms'] }
$env:LARP_PROMPTS = $opt['prompts']
$env:LARP_CONTROLS = $opt['controls']
if ($opt['controls'] -eq 'pad') { $env:LARP_MAP_MOUSE = '0' }

# Proven CPU / runtime switches
$env:LARP_AUDIO_LOCK = '1'
$env:LARP_TEXTURE_AT_CACHE = '1'
$env:LARP_COPY_MEMO = '1'
$env:LARP_REFLEX_SLEEP = '0'
$env:LARP_DESCRIPTOR_STRIPES = '2'

# Ultimate GPU Shader Compiler + NVIDIA Wave32 Pack switches
$env:LARP_HOST_NATIVE16 = '1'
$env:LARP_HOST_FLOAT = '1'
$env:LARP_SHADER_OPT_LICM = '1'
$env:LARP_W32_BARRIER_OPT = '1'
$env:LARP_MESH_LS32 = 'auto'
$env:LARP_COALESCE_SENDS = '1'
if ($NoScatter) { $env:LARP_HEAP_SCATTER = '0'; Write-Host 'LARP_HEAP_SCATTER=0 (COPY DMA only)' }
if ($CardTimes) { $env:LARP_CARD_TIMES = '1'; Write-Host 'LARP_CARD_TIMES=1 (GPU time breakdown, slight overhead)' }

$larpExe = Join-Path $bin 'larp-gpu-pack.exe'
$logs = Join-Path $here 'logs'
New-Item -ItemType Directory -Force $env:LARP_CACHE_DIR, $env:LARP_DATA_DIR, $logs | Out-Null
$log = Join-Path $logs 'play-gpu-pack.log'
if (Test-Path $log) { Copy-Item -Force $log (Join-Path $logs 'play-gpu-pack.prev.log') }
Set-Location $here
$args_ = @('run', "`"$title`"", '--execute')
if ($SeriesS) { $args_ += @('--console', 'series-s') }
if ($opt['stream_budget'] -ne 'default') { $args_ += @('--stream-budget', $opt['stream_budget']) }
$args_ += '--'
if (-not $Intro) { $args_ += '-skipToIIS' }
Write-Host "GPU SHADER PACK: $larpExe"
Write-Host "cache (isolated): $($env:LARP_CACHE_DIR)"
Write-Host "game: $title, as an Xbox Series $(if ($SeriesS) { 'S' } else { 'X' })"
Write-Host "options.ini: $($opt['frame_rate']) frames a second, stream budget $($opt['stream_budget'])"
Write-Host "log:  $log"
$p = Start-Process -FilePath $larpExe -ArgumentList $args_ -NoNewWindow -PassThru `
    -RedirectStandardOutput $log -RedirectStandardError "$log.err"
$null = $p.Handle
$p.WaitForExit()
Get-Content "$log.err" | Add-Content $log
Remove-Item -LiteralPath "$log.err"
Add-Content $log "launcher       NoScatter=$NoScatter CardTimes=$CardTimes LARP_HEAP_SCATTER=$($env:LARP_HEAP_SCATTER) LARP_CARD_TIMES=$($env:LARP_CARD_TIMES)"
Write-Host "exit $($p.ExitCode)"
exit $p.ExitCode