# GMWindow autotest probe helper (Windows). Runs in the desktop session beside the game and does what a person would:
# shows a solid green backdrop on the primary monitor (behind the game), counts clicks that reach it, reads screen
# pixels, clicks, presses the test hotkey, clicks the game's tray icon and picks from its menu, drags with the mouse.
# Protocol: see scripts/scr_gw_demo_checks. The game writes <save>\gmwindow_probe_req.txt, this answers in
# <save>\gmwindow_probe_res.txt.
# Usage: gw_probe_helper.ps1 [-Save <folder>] [-Log <file>] [-Minutes 10]
param([string]$Save = (Join-Path $env:LOCALAPPDATA 'GMWindow'), [string]$Log = '', [int]$Minutes = 10)
$ErrorActionPreference = 'Continue'

Add-Type -AssemblyName System.Windows.Forms, System.Drawing
Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public static class GwProbe
{
    [DllImport("user32.dll")] public static extern bool SetProcessDpiAwarenessContext(IntPtr v);
    [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
    [DllImport("user32.dll")] public static extern void mouse_event(uint f, int dx, int dy, uint d, UIntPtr e);
    [DllImport("user32.dll")] public static extern void keybd_event(byte vk, byte scan, uint f, UIntPtr e);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern IntPtr FindWindowW(string cls, string title);
    [DllImport("user32.dll")] public static extern IntPtr GetDC(IntPtr h);
    [DllImport("user32.dll")] public static extern int ReleaseDC(IntPtr h, IntPtr dc);
    [DllImport("gdi32.dll")] public static extern uint GetPixel(IntPtr dc, int x, int y);
    [DllImport("user32.dll", EntryPoint = "GetWindowLongPtrW")] public static extern IntPtr GetWindowLongPtr(IntPtr h, int i);
    [DllImport("user32.dll", EntryPoint = "SetWindowLongPtrW")] public static extern IntPtr SetWindowLongPtr(IntPtr h, int i, IntPtr v);
    // clicks on the backdrop must not activate it: an activated topmost window would rise above the game
    public static void NoActivate(IntPtr h)
    {
        long ex = GetWindowLongPtr(h, -20).ToInt64();
        SetWindowLongPtr(h, -20, new IntPtr(ex | 0x08000000L));
    }
    [StructLayout(LayoutKind.Sequential)] public struct RECT { public int left, top, right, bottom; }
    [StructLayout(LayoutKind.Sequential)] public struct NOTIFYICONIDENTIFIER { public uint cbSize; public IntPtr hWnd; public uint uID; public Guid guidItem; }
    [DllImport("shell32.dll")] public static extern int Shell_NotifyIconGetRect(ref NOTIFYICONIDENTIFIER id, out RECT r);
    public const uint LDOWN = 0x2, LUP = 0x4, RDOWN = 0x8, RUP = 0x10;

    public static uint Pixel(int x, int y)
    {
        IntPtr dc = GetDC(IntPtr.Zero);
        uint c = GetPixel(dc, x, y);
        ReleaseDC(IntPtr.Zero, dc);
        return c;
    }
    // the tray icon's centre, or false when the shell does not show it (overflow hidden)
    public static bool TrayPoint(out int x, out int y)
    {
        x = 0; y = 0;
        IntPtr h = FindWindowW("GMWindowUI", null);
        if (h == IntPtr.Zero) return false;
        NOTIFYICONIDENTIFIER id = new NOTIFYICONIDENTIFIER();
        id.cbSize = (uint)Marshal.SizeOf(typeof(NOTIFYICONIDENTIFIER));
        id.hWnd = h;
        id.uID = 1;
        RECT r;
        if (Shell_NotifyIconGetRect(ref id, out r) != 0) return false;
        if (r.right <= r.left || r.bottom <= r.top) return false;
        x = (r.left + r.right) / 2; y = (r.top + r.bottom) / 2;
        return true;
    }
}
'@
[GwProbe]::SetProcessDpiAwarenessContext([IntPtr](-4)) | Out-Null   # per-monitor v2: desktop pixels, like the game

function Write-Log([string]$t) { if ($Log -ne '') { Add-Content -Path $Log -Value ("{0:HH:mm:ss.fff} {1}" -f (Get-Date), $t) } }

$script:clicks = 0
$form = New-Object System.Windows.Forms.Form
$form.FormBorderStyle = 'None'
$form.BackColor = [System.Drawing.Color]::FromArgb(0, 255, 0)
$form.ShowInTaskbar = $false
$form.StartPosition = 'Manual'
$form.Bounds = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
$form.Text = 'GMWindow probe backdrop'
$form.Add_MouseDown({ $script:clicks++; Write-Log "backdrop click $script:clicks" })

$req = Join-Path $Save 'gmwindow_probe_req.txt'
$res = Join-Path $Save 'gmwindow_probe_res.txt'
$resTmp = Join-Path $Save 'gmwindow_probe_res.tmp'
New-Item -ItemType Directory -Force $Save | Out-Null
Remove-Item $req, $res -ErrorAction SilentlyContinue

function Wait-Pump([int]$ms)
{
    $t = [Diagnostics.Stopwatch]::StartNew()
    while ($t.ElapsedMilliseconds -lt $ms) { [System.Windows.Forms.Application]::DoEvents(); Start-Sleep -Milliseconds 10 }
}
function Click-At([int]$x, [int]$y, [bool]$right = $false)
{
    [GwProbe]::SetCursorPos($x, $y) | Out-Null
    Wait-Pump 60
    if ($right) { [GwProbe]::mouse_event([GwProbe]::RDOWN, 0, 0, 0, [UIntPtr]::Zero); Wait-Pump 40; [GwProbe]::mouse_event([GwProbe]::RUP, 0, 0, 0, [UIntPtr]::Zero) }
    else { [GwProbe]::mouse_event([GwProbe]::LDOWN, 0, 0, 0, [UIntPtr]::Zero); Wait-Pump 40; [GwProbe]::mouse_event([GwProbe]::LUP, 0, 0, 0, [UIntPtr]::Zero) }
    Wait-Pump 250
}
# the tray icon's centre; the shell places a new icon a moment later, so try for up to 3 s
function Find-Tray
{
    for ($i = 0; $i -lt 30; $i++)
    {
        $x = 0; $y = 0
        if ([GwProbe]::TrayPoint([ref]$x, [ref]$y)) { return @($x, $y) }
        Wait-Pump 100
    }
    return $null
}
function Key([byte]$vk, [bool]$up) { [GwProbe]::keybd_event($vk, 0, $(if ($up) { 2 } else { 0 }), [UIntPtr]::Zero) }

function Run-Command([string]$line)
{
    $p = $line.Trim() -split '\s+'
    switch ($p[0])
    {
        'ping' { return 'ok' }
        # raise: the backdrop goes above every normal window (other programs' dialogs); the game, made topmost after
        # this, stays above it
        'raise' { $form.TopMost = $true; Wait-Pump 100; return 'ok' }
        'clicks' { Wait-Pump 100; return "clicks $script:clicks" }
        'sample'
        {
            $c = [GwProbe]::Pixel([int]$p[1], [int]$p[2])
            return "rgb $($c -band 0xFF) $(($c -shr 8) -band 0xFF) $(($c -shr 16) -band 0xFF)"
        }
        'click' { Click-At ([int]$p[1]) ([int]$p[2]); return 'ok' }
        'shot'
        {
            # shot x y w h name: a PNG of that screen area (what a person sees) in the save folder
            $bmp = New-Object System.Drawing.Bitmap ([int]$p[3]), ([int]$p[4])
            $g = [System.Drawing.Graphics]::FromImage($bmp)
            $g.CopyFromScreen([int]$p[1], [int]$p[2], 0, 0, $bmp.Size)
            $g.Dispose()
            $bmp.Save((Join-Path $Save $p[5]), [System.Drawing.Imaging.ImageFormat]::Png)
            $bmp.Dispose()
            return 'ok'
        }
        'hotkey'
        {
            # Ctrl+Alt+Shift+F12
            Key 0x11 $false; Key 0x12 $false; Key 0x10 $false; Wait-Pump 30
            Key 0x7B $false; Wait-Pump 30; Key 0x7B $true; Wait-Pump 30
            Key 0x10 $true; Key 0x12 $true; Key 0x11 $true
            Wait-Pump 200
            return 'ok'
        }
        'trayclick'
        {
            $t = Find-Tray
            if (-not $t) { return 'err tray icon not visible' }
            $x = $t[0]; $y = $t[1]
            Click-At $x $y
            return "ok $x $y"
        }
        'traymenu'
        {
            $t = Find-Tray
            if (-not $t) { return 'err tray icon not visible' }
            $x = $t[0]; $y = $t[1]
            Click-At $x $y $true
            Wait-Pump 500
            Key 0x28 $false; Key 0x28 $true; Wait-Pump 100     # Down: the first item
            Key 0x0D $false; Key 0x0D $true; Wait-Pump 300     # Enter
            return "ok $x $y"
        }
        'drag'
        {
            $x = [int]$p[1]; $y = [int]$p[2]; $dx = [int]$p[3]; $dy = [int]$p[4]
            [GwProbe]::SetCursorPos($x, $y) | Out-Null
            Wait-Pump 80
            [GwProbe]::mouse_event([GwProbe]::LDOWN, 0, 0, 0, [UIntPtr]::Zero)
            Wait-Pump 300    # the game sees the press and calls window_ext_begin_drag
            for ($i = 1; $i -le 20; $i++)
            {
                [GwProbe]::SetCursorPos($x + [int]($dx * $i / 20), $y + [int]($dy * $i / 20)) | Out-Null
                Wait-Pump 30
            }
            Wait-Pump 200
            [GwProbe]::mouse_event([GwProbe]::LUP, 0, 0, 0, [UIntPtr]::Zero)
            Wait-Pump 200
            return 'ok'
        }
        'quit' { $script:quit = $true; return 'ok' }
        default { return "err unknown command $($p[0])" }
    }
}

$script:quit = $false
$script:busy = $false
$deadline = (Get-Date).AddMinutes($Minutes)
$timer = New-Object System.Windows.Forms.Timer
$timer.Interval = 50
$timer.Add_Tick({
    if ($script:busy) { return }
    if ($script:quit -or (Get-Date) -gt $deadline) { $timer.Stop(); $form.Close(); return }
    if (-not (Test-Path $req)) { return }
    $script:busy = $true
    try
    {
        $lines = @(Get-Content $req -ErrorAction Stop)
        Remove-Item $req -Force -ErrorAction SilentlyContinue
        if ($lines.Count -gt 0 -and $lines[0] -like 'seq *')
        {
            $out = @($lines[0])
            for ($i = 1; $i -lt $lines.Count; $i++)
            {
                if ($lines[$i].Trim() -eq '') { continue }
                $a = Run-Command $lines[$i]
                Write-Log "$($lines[$i]) -> $a"
                $out += $a
            }
            Set-Content -Path $resTmp -Value $out -Encoding ascii
            Move-Item -Force $resTmp $res
        }
    }
    catch { Write-Log "error: $_" }
    $script:busy = $false
})
$form.Add_Shown({ [GwProbe]::NoActivate($form.Handle); $timer.Start(); Write-Log "backdrop up $($form.Bounds)" })
[System.Windows.Forms.Application]::Run($form)
Write-Log 'helper exit'
