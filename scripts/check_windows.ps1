# Opens a finished Windows package once, in real windows, on Windows itself. A launch check, not a play test (about 2 minutes).
#
#   pwsh -File scripts/check_windows.ps1 -Package Cybernator-Windows.zip -Folder NEW_EMPTY_FOLDER [-Rom ROM_OR_ZIP]
#
# Unpacks the package as it is into the folder, starts the program with its settings there and without sound, waits for its
# window, takes a picture of that window only, and stops that one process. First the start window; with -Rom, then the game.
# It clicks nothing: if Windows asks something, the check fails and the question is left alone.
#
# What counts is the window as it stands on the screen: with some graphics drivers it is black there although the program has
# drawn everything (found by the Gargoyle's Quest and ActRaiser 2 projects). So the window goes to the upper left, on top, and
# the upper left part of its inside is copied. LOOK at the pictures. If one shows anything else, a notification for instance,
# delete it at once and keep nothing of it.
#
# A still picture does not show that a game crawls, so the game runs three times, as it comes, with vsync on and off, and must
# make about 60 pictures a second each time. With nobody at the PC for a while, Windows itself refreshes its desktop only about
# 3 times a second, and every window that waits for it crawls (found by the Vagrant Story project). So the desktop's own rate
# is measured beside the game's; if that is low, only the run without vsync is judged, and the others have to be repeated with
# somebody at the PC.
param(
    [Parameter(Mandatory)][string]$Package,
    [Parameter(Mandatory)][string]$Folder,
    [string]$Rom = ''
)
$ErrorActionPreference = 'Stop'
if ((Test-Path $Folder) -and (Get-ChildItem $Folder -Force | Select-Object -First 1)) { throw "$Folder is not empty" }
$null = New-Item -ItemType Directory -Force $Folder
$Folder = (Resolve-Path $Folder).Path
if ($Rom) { $Rom = (Resolve-Path $Rom).Path }
Expand-Archive -LiteralPath $Package -DestinationPath $Folder
$exe = Get-ChildItem $Folder -Recurse -Filter *.exe
if (@($exe).Count -ne 1) { throw "expected one program in the package, found $(@($exe).Count)" }

Add-Type -AssemblyName System.Drawing
Add-Type -Namespace Win -Name Api -MemberDefinition @'
[System.Runtime.InteropServices.StructLayout(System.Runtime.InteropServices.LayoutKind.Sequential)] public struct Rect { public int L, T, R, B; }
[System.Runtime.InteropServices.StructLayout(System.Runtime.InteropServices.LayoutKind.Sequential)] public struct Point { public int X, Y; }
[System.Runtime.InteropServices.DllImport("user32.dll")] public static extern System.IntPtr SetThreadDpiAwarenessContext(System.IntPtr c);
[System.Runtime.InteropServices.DllImport("user32.dll")] public static extern bool GetClientRect(System.IntPtr w, out Rect r);
[System.Runtime.InteropServices.DllImport("user32.dll")] public static extern bool ClientToScreen(System.IntPtr w, ref Point p);
[System.Runtime.InteropServices.DllImport("user32.dll")] public static extern bool SetWindowPos(System.IntPtr w, System.IntPtr after, int x, int y, int cx, int cy, uint flags);
[System.Runtime.InteropServices.DllImport("dwmapi.dll")] public static extern int DwmFlush();
'@

# Copies the upper left part of the window's inside from the screen. Gives how many colours it has.
function Save-Window([IntPtr]$Window, [string]$File) {
    $null = [Win.Api]::SetThreadDpiAwarenessContext([IntPtr]::new(-4))
    $null = [Win.Api]::SetWindowPos($Window, [IntPtr]::new(-1), 0, 0, 0, 0, 0x41)       # on top, upper left, same size
    Start-Sleep -Milliseconds 1200
    $r = New-Object Win.Api+Rect
    $o = New-Object Win.Api+Point
    if (-not [Win.Api]::GetClientRect($Window, [ref]$r) -or -not [Win.Api]::ClientToScreen($Window, [ref]$o) -or $r.R -le 0 -or $r.B -le 0) { return 0 }
    $b = [System.Drawing.Bitmap]::new([Math]::Min($r.R, 1000), [Math]::Min($r.B, 520))
    try {
        $g = [System.Drawing.Graphics]::FromImage($b)
        $g.CopyFromScreen($o.X, $o.Y, 0, 0, $b.Size)
        $g.Dispose()
        $b.Save($File, [System.Drawing.Imaging.ImageFormat]::Png)
        $seen = [System.Collections.Generic.HashSet[int]]::new()
        for ($y = 2; $y -lt $b.Height; $y += 7) { for ($x = 2; $x -lt $b.Width; $x += 7) { $null = $seen.Add($b.GetPixel($x, $y).ToArgb()) } }
        return $seen.Count
    } finally { $b.Dispose() }
}

# How often a second Windows refreshes its desktop now.
function Get-DesktopRate {
    $clock = [System.Diagnostics.Stopwatch]::StartNew()
    $n = 0
    while ($clock.ElapsedMilliseconds -lt 1500) { if ([Win.Api]::DwmFlush() -ne 0) { return 0 }; $n++ }
    return [int]($n / $clock.Elapsed.TotalSeconds)
}

$bad = 0
$open = 0           # runs that could not be judged
function Open-Once([string]$Name, [string[]]$Options, [int]$Seconds, [string]$Ini = '') {
    $data = Join-Path $Folder "$Name-data"
    $null = New-Item -ItemType Directory $data
    if ($Ini) { Set-Content -LiteralPath (Join-Path $data 'config.ini') $Ini }
    $log = Join-Path $Folder "$Name.log"
    $all = @('--data-dir', "`"$data`"") + $Options
    $p = Start-Process -FilePath $exe.FullName -WorkingDirectory $exe.DirectoryName -ArgumentList $all -PassThru `
        -RedirectStandardError $log -RedirectStandardOutput "$log.out"
    $null = $p.Handle                       # keeps the exit code readable
    try {
        $end = (Get-Date).AddSeconds(30)
        while ((Get-Date) -lt $end -and -not $p.HasExited -and $p.MainWindowHandle -eq [IntPtr]::Zero) { Start-Sleep -Milliseconds 300; $p.Refresh() }
        if ($p.HasExited) { Write-Output "FAIL $Name`: ended by itself, code $($p.ExitCode)"; $script:bad++; return }
        if ($p.MainWindowHandle -eq [IntPtr]::Zero) { Write-Output "FAIL $Name`: no window after 30 s (a question from Windows?)"; $script:bad++; return }
        Start-Sleep -Seconds $Seconds
        $p.Refresh()
        if ($p.HasExited) { Write-Output "FAIL $Name`: ended by itself, code $($p.ExitCode)"; $script:bad++; return }
        $picture = Join-Path $Folder "$Name.png"
        $colours = Save-Window $p.MainWindowHandle $picture
        $state = if ($colours -gt 20 -and $p.Responding) { 'ok  ' } else { $script:bad++; 'FAIL' }
        Write-Output "$state $Name`: window '$($p.MainWindowTitle)', answers: $($p.Responding), $colours colours on the screen, $picture"
    } finally {
        if (-not $p.HasExited) { Stop-Process -Id $p.Id -Confirm:$false }       # this one only
    }
}

# The game for 900 pictures, 15 seconds; it ends by itself, because only then all of its log is written.
function Measure-Speed([string]$Name, [string[]]$Options, [string]$Ini = '', [switch]$NoVSync) {
    $data = Join-Path $Folder "$Name-data"
    $null = New-Item -ItemType Directory $data
    if ($Ini) { Set-Content -LiteralPath (Join-Path $data 'config.ini') $Ini }
    $log = Join-Path $Folder "$Name.log"
    $env:SNESRECOMP_RUN_FRAMES = '900'
    $p = Start-Process -FilePath $exe.FullName -WorkingDirectory $exe.DirectoryName -PassThru `
        -ArgumentList (@('--data-dir', "`"$data`"") + $Options) -RedirectStandardError $log -RedirectStandardOutput "$log.out"
    Remove-Item Env:SNESRECOMP_RUN_FRAMES
    Start-Sleep -Seconds 5
    $desktop = Get-DesktopRate
    if (-not $p.WaitForExit(60000)) { Stop-Process -Id $p.Id -Confirm:$false }          # this one only
    $seen = @(Select-String -Path $log -Pattern '\[fps\] (\d+) fps' | ForEach-Object { [int]$_.Matches[0].Groups[1].Value } | Select-Object -Skip 2)
    $middle = if ($seen.Count) { ($seen | Sort-Object)[[int][Math]::Floor($seen.Count / 2)] } else { 0 }
    $state = if ($middle -ge 58 -and $middle -le 62) { 'ok  ' } elseif (-not $NoVSync -and $desktop -lt 50) { $script:open++; 'OPEN' } else { $script:bad++; 'FAIL' }
    Write-Output "$state $Name`: $middle pictures a second (lowest $(($seen | Measure-Object -Minimum).Minimum), $($seen.Count) seconds); the desktop itself: $desktop"
}

$before = $env:SDL_AUDIO_DRIVER
$env:SDL_AUDIO_DRIVER = 'dummy'             # no sound
$env:SNESRECOMP_FPS = '1'                   # the program notes its pictures a second
try {
    Open-Once 'start' @() 6
    if ($Rom) {
        $play = @('--no-launcher', '--rom', "`"$Rom`"")
        Open-Once 'hint' $play 2             # "Menu: ..." must stand there
        Open-Once 'game' $play 28
        Measure-Speed 'as-it-comes' $play
        Measure-Speed 'vsync-on' $play "[Graphics]`nVSync = 1"
        Measure-Speed 'vsync-off' $play "[Graphics]`nVSync = 0" -NoVSync
    }
} finally { $env:SDL_AUDIO_DRIVER = $before; Remove-Item Env:SNESRECOMP_FPS -ErrorAction Ignore }
if ($open) { Write-Output "$open run(s) not judged: the desktop was asleep. Repeat with somebody at the PC." }
Write-Output $(if ($bad) { "$bad FAILED" } else { 'opens on Windows 11 (launch check only)' })
exit $bad
