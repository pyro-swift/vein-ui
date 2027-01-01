# Dedicated, unlocked Windows desktop only. Operate only on the spawned client.
param([Parameter(Mandatory)][string]$Build, [Parameter(Mandatory)][string]$Out)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
Add-Type @'
using System;
using System.Runtime.InteropServices;
public static class Client {
    [DllImport("user32.dll")] public static extern IntPtr SetThreadDpiAwarenessContext(IntPtr context);
    [DllImport("user32.dll")] public static extern uint GetDpiForWindow(IntPtr hwnd);
    [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr hwnd);
    [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr hwnd, int command);
    [DllImport("user32.dll")] public static extern bool PostMessage(IntPtr hwnd, uint msg, IntPtr wp, IntPtr lp);
    [DllImport("user32.dll")] public static extern bool GetClientRect(IntPtr hwnd, out Rect rect);
    [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr hwnd, out Rect rect);
    [DllImport("user32.dll")] public static extern bool ClientToScreen(IntPtr hwnd, ref Point point);
    [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr hwnd, IntPtr after, int x, int y, int w, int h, uint flags);
    public struct Rect { public int left, top, right, bottom; }
    public struct Point { public int x,y; }
}
'@
function Fit($hwnd, $width, $height) {
    $c = New-Object Client+Rect
    $w = New-Object Client+Rect
    if (![Client]::GetClientRect($hwnd,[ref]$c) -or ![Client]::GetWindowRect($hwnd,[ref]$w)) { throw 'no geometry' }
    if (![Client]::SetWindowPos($hwnd,[IntPtr]::Zero,0,0,($w.right-$w.left+$width-$c.right),($w.bottom-$w.top+$height-$c.bottom),22)) { throw 'resize' }
}
function Sample($process, $clock, $action, $index, $dir) {
    $process.Refresh()
    if ($process.HasExited) { throw 'process exited' }
    "$index,$action,$($clock.ElapsedMilliseconds),$($process.TotalProcessorTime.Ticks),$($process.PrivateMemorySize64),$($process.WorkingSet64)" |
        Add-Content "$dir/samples.csv" -Encoding ASCII
}
function Observe($process, $events, $dir) {
    $wait = [Diagnostics.Stopwatch]::StartNew()
    do {
        Start-Sleep -Milliseconds 100
        $process.Refresh()
        $hwnd = $process.MainWindowHandle
        if ($wait.ElapsedMilliseconds -gt 15000) { throw 'no window' }
    } until ($hwnd -ne [IntPtr]::Zero)
    $scale = [Client]::GetDpiForWindow($hwnd) / 96
    if ($scale -le 0) { throw 'DPI unavailable' }
    Set-Content "$dir/scale" $scale -Encoding ASCII
    Fit $hwnd (720*$scale) (480*$scale)
    Start-Sleep -Milliseconds 500
    $clock = [Diagnostics.Stopwatch]::StartNew()
    for ($i=0; $i -lt $events.Count; $i++) {
        $e = $events[$i]
        $width = [int]($scale*$e.width)
        $height = [int]($scale*$e.height)
        while ($clock.ElapsedMilliseconds -lt $e.ms) { Start-Sleep -Milliseconds 5 }
        Sample $process $clock $e.action $i $dir
        if ($clock.ElapsedMilliseconds -gt ($e.ms+100)) { throw "late event $i" }
        if ($e.action -ne 'restore' -and [Client]::GetForegroundWindow() -ne $hwnd) { throw "not foreground $i" }
        if ($e.action -eq 'hide') { [void][Client]::ShowWindow($hwnd,0) }
        if ($e.action -eq 'restore') { [void][Client]::ShowWindow($hwnd,5) }
        if ($e.action -eq 'resize') { Fit $hwnd $width $height }
        if ($e.action -in 'select','update','scroll','resize') {
            $y = if ($e.action -eq 'select') { 444 } else { 60 }
            $point = [IntPtr]([int]($scale*160) + ([int]($scale*$y) -shl 16))
            if (![Client]::PostMessage($hwnd,513,[IntPtr]1,$point) -or ![Client]::PostMessage($hwnd,514,[IntPtr]0,$point)) { throw "post failed $i" }
        }
        Start-Sleep -Milliseconds 300
        if ([Client]::IsWindowVisible($hwnd) -ne $e.visible) { throw "visibility $i" }
        if (!$e.visible) { continue }
        if ([Client]::GetForegroundWindow() -ne $hwnd -or [Client]::GetDpiForWindow($hwnd) -ne (96*$scale)) { throw "foreground or scale $i" }
        $p = New-Object Client+Point
        $r = New-Object Client+Rect
        if (![Client]::GetClientRect($hwnd,[ref]$r) -or $r.right -ne $width -or $r.bottom -ne $height -or ![Client]::ClientToScreen($hwnd,[ref]$p)) { throw "client $i" }
        $image = [Drawing.Bitmap]::new($width,$height)
        $g = [Drawing.Graphics]::FromImage($image)
        try {
            $g.CopyFromScreen($p.x,$p.y,0,0,$image.Size)
            $image.Save("$dir/$i.png",[Drawing.Imaging.ImageFormat]::Png)
        } finally { $g.Dispose(); $image.Dispose() }
    }
}
$Build = (Resolve-Path $Build).Path
$Out = (New-Item -ItemType Directory -Path $Out).FullName
python "$PSScriptRoot/../list320/trace.py" export | Set-Content "$Out/trace.json" -Encoding ASCII
$trace = Get-Content "$Out/trace.json" -Raw | ConvertFrom-Json
if (!$trace.events) { throw 'missing trace' }
Get-CimInstance Win32_VideoController | Select-Object Name,DriverVersion,CurrentRefreshRate | ConvertTo-Json | Set-Content "$Out/inventory.json"
$names = 'd3d12','d3d11','gpui','rune'
$old = [Client]::SetThreadDpiAwarenessContext([IntPtr](-4))
if (!$old.ToInt64()) { throw 'no DPI awareness' }
try {
    for ($i=0; $i -lt 3; $i++) {
        for ($j=0; $j -lt 4; $j++) {
            $name = $names[($i+$j)%4]
            $dir = (New-Item -ItemType Directory -Path "$Out/$i-$name").FullName
            $app = $null
            try {
                (Get-FileHash "$Build/$name.exe").Hash | Set-Content "$dir/sha256" -Encoding ASCII
                $app = Start-Process "$Build/$name.exe" -WorkingDirectory $dir -PassThru -RedirectStandardError "$dir/stderr" -RedirectStandardOutput "$dir/stdout"
                Observe $app $trace.events $dir
                Set-Content "$dir/status" 'captured' -Encoding ASCII
            } catch { Set-Content "$dir/status" "$_" -Encoding ASCII }
            finally { if ($app -and !$app.HasExited) { $app.Kill(); $app.WaitForExit() } }
        }
    }
} finally { [void][Client]::SetThreadDpiAwarenessContext($old) }
