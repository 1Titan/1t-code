#requires -Version 5.1
<#
.SYNOPSIS
  Launch the 1t-code desktop app on an isolated data directory and capture
  window screenshots for the BaoCode port evidence set.

.DESCRIPTION
  Powershell 5.1 / 7 compatible. Steps:
    1. Wait for build/windows/x64/runner/Release/1t-code.exe (up to -WaitMinutes,
       logging every -PollMinutes). If still missing, print a hint and exit 2.
    2. Launch it with ONE_T_DATA_DIR pointed at a fresh temp folder (the app's
       documented data-folder override, lib/platform/data_dir.dart) and record
       before/after snapshots of %USERPROFILE%\.1t-code and %APPDATA% names.
    3. Wait for the main window (title containing "1t-code").
    4. Capture the window (PrintWindow PW_RENDERFULLCONTENT, fallback
       Graphics.CopyFromScreen) to docs/port/shots-app/01-launch.png.
    5. Send input via SendInput: Ctrl+, (settings), Shift+Tab (next mode while
       chat input focused), Ctrl+. (mode picker); capture 02..04.
    6. Close the app; write capture-log.txt with everything observed.

  Exit codes: 0 = captured, 2 = exe not found, 3 = launch/window/capture failure.
#>
param(
  [int]$WaitMinutes = 20,
  [int]$PollMinutes = 2,
  [switch]$NoWait,
  [string]$ExeName = '1t-code.exe',
  [string]$WindowTitle = '1t-code',
  [string]$DataDir = '',
  [string]$OutDir = '',
  [string]$RepoRoot = '',
  [int]$WindowW = 1536,
  [int]$WindowH = 1140,
  [switch]$KeepRunning
)

$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch {}

if (-not $RepoRoot) {
  $RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
}
$ReleaseDir = Join-Path $RepoRoot 'build\windows\x64\runner\Release'
$ExePath = Join-Path $ReleaseDir $ExeName
if (-not $OutDir) { $OutDir = Join-Path $RepoRoot 'docs\port\shots-app' }
if (-not $DataDir) {
  $DataDir = Join-Path $env:TEMP ('1t-code-shots-data-' + $PID)
}
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null

$logLines = New-Object System.Collections.Generic.List[string]
function Log([string]$msg) {
  $line = ('[{0}] {1}' -f (Get-Date -Format 'HH:mm:ss'), $msg)
  Write-Host $line
  $logLines.Add($line) | Out-Null
}

# ---------------------------------------------------------------- native code
Add-Type -AssemblyName System.Drawing
$nativeSource = @'
using System;
using System.Collections.Generic;
using System.Drawing;
using System.Drawing.Imaging;
using System.Runtime.InteropServices;
using System.Text;

public static class ShotNative
{
    [StructLayout(LayoutKind.Sequential)] public struct RECT { public int Left, Top, Right, Bottom; }
    [StructLayout(LayoutKind.Sequential)] public struct POINT { public int X, Y; }
    public delegate bool EnumWindowsProc(IntPtr hWnd, IntPtr lParam);

    [DllImport("user32.dll")] static extern bool EnumWindows(EnumWindowsProc cb, IntPtr lParam);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetWindowText(IntPtr hWnd, StringBuilder sb, int max);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetWindowTextLength(IntPtr hWnd);
    [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr hWnd);
    [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr hWnd, out uint pid);
    [DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr hWnd, out RECT r);
    [DllImport("user32.dll")] static extern bool GetClientRect(IntPtr hWnd, out RECT r);
    [DllImport("user32.dll")] static extern bool ClientToScreen(IntPtr hWnd, ref POINT p);
    [DllImport("user32.dll")] static extern bool PrintWindow(IntPtr hWnd, IntPtr hdc, uint flags);
    [DllImport("user32.dll")] static extern bool SetForegroundWindow(IntPtr hWnd);
    [DllImport("user32.dll")] static extern bool ShowWindow(IntPtr hWnd, int cmd);
    [DllImport("user32.dll")] static extern bool BringWindowToTop(IntPtr hWnd);
    [DllImport("user32.dll")] static extern IntPtr SetActiveWindow(IntPtr hWnd);
    [DllImport("user32.dll")] static extern bool SetCursorPos(int x, int y);
    [DllImport("user32.dll")] static extern bool IsIconic(IntPtr hWnd);
    [DllImport("user32.dll")] static extern bool SetWindowPos(IntPtr hWnd, IntPtr after, int x, int y, int w, int h, uint flags);
    [DllImport("user32.dll")] static extern int GetSystemMetrics(int index);
    [DllImport("user32.dll")] static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
    [DllImport("user32.dll")] static extern uint MapVirtualKey(uint code, uint type);
    [DllImport("user32.dll")] static extern bool AttachThreadInput(uint idAttach, uint idAttachTo, bool fAttach);
    [DllImport("kernel32.dll")] static extern uint GetCurrentThreadId();
    [DllImport("user32.dll", SetLastError = true)] static extern uint SendInput(uint n, INPUT[] inputs, int size);

    [StructLayout(LayoutKind.Sequential)] struct MOUSEINPUT { public int dx, dy; public uint mouseData, dwFlags, time; public IntPtr dwExtraInfo; }
    [StructLayout(LayoutKind.Sequential)] struct KEYBDINPUT { public ushort wVk, wScan; public uint dwFlags, time; public IntPtr dwExtraInfo; }
    [StructLayout(LayoutKind.Explicit)] struct InputUnion { [FieldOffset(0)] public MOUSEINPUT mi; [FieldOffset(0)] public KEYBDINPUT ki; }
    [StructLayout(LayoutKind.Sequential)] struct INPUT { public uint type; public InputUnion U; }

    public static int LastInputCount = -1;

    static void SendKeyRaw(ushort vk, bool down)
    {
        INPUT inp = new INPUT();
        inp.type = 1;
        inp.U.ki.wVk = vk;
        inp.U.ki.wScan = (ushort)MapVirtualKey(vk, 0);
        inp.U.ki.dwFlags = down ? 0u : 2u;
        LastInputCount = (int)SendInput(1, new INPUT[] { inp }, Marshal.SizeOf(typeof(INPUT)));
    }

    public static void KeyDown(ushort vk) { SendKeyRaw(vk, true); }
    public static void KeyUp(ushort vk) { SendKeyRaw(vk, false); }
    public static void Tap(ushort vk)
    {
        SendKeyRaw(vk, true);
        System.Threading.Thread.Sleep(40);
        SendKeyRaw(vk, false);
        System.Threading.Thread.Sleep(40);
    }
    public static void Chord(ushort[] mods, ushort key)
    {
        for (int i = 0; i < mods.Length; i++) { SendKeyRaw(mods[i], true); System.Threading.Thread.Sleep(30); }
        SendKeyRaw(key, true); System.Threading.Thread.Sleep(40);
        SendKeyRaw(key, false); System.Threading.Thread.Sleep(30);
        for (int i = mods.Length - 1; i >= 0; i--) { SendKeyRaw(mods[i], false); System.Threading.Thread.Sleep(30); }
    }
    public static void Click(int x, int y)
    {
        SetCursorPos(x, y);
        System.Threading.Thread.Sleep(60);
        INPUT down = new INPUT(); down.type = 0; down.U.mi.dwFlags = 0x0002;
        INPUT up = new INPUT(); up.type = 0; up.U.mi.dwFlags = 0x0004;
        INPUT[] seq = new INPUT[] { down, up };
        LastInputCount = (int)SendInput(2, seq, Marshal.SizeOf(typeof(INPUT)));
        System.Threading.Thread.Sleep(60);
    }

    public static IntPtr[] WindowsOf(uint pid)
    {
        List<IntPtr> found = new List<IntPtr>();
        EnumWindows(delegate(IntPtr h, IntPtr l)
        {
            uint p;
            GetWindowThreadProcessId(h, out p);
            if (p == pid && IsWindowVisible(h) && GetWindowTextLength(h) > 0) found.Add(h);
            return true;
        }, IntPtr.Zero);
        return found.ToArray();
    }

    public static string TitleOf(IntPtr h)
    {
        StringBuilder sb = new StringBuilder(512);
        GetWindowText(h, sb, 512);
        return sb.ToString();
    }

    public static void ForceSize(IntPtr h, int w, int hgt, out int finalW, out int finalH)
    {
        int sw = GetSystemMetrics(0);
        int sh = GetSystemMetrics(1);
        if (w > sw - 40) w = sw - 40;
        if (hgt > sh - 80) hgt = sh - 80;
        SetWindowPos(h, IntPtr.Zero, 40, 40, w, hgt, 0x0004 | 0x0002); // SWP_NOZORDER|SWP_SHOWWINDOW
        finalW = w;
        finalH = hgt;
    }

    public static bool Activate(IntPtr h)
    {
        if (IsIconic(h)) ShowWindow(h, 9);
        ShowWindow(h, 5);
        uint pid;
        uint tid = GetWindowThreadProcessId(h, out pid);
        uint cur = GetCurrentThreadId();
        AttachThreadInput(cur, tid, true);
        BringWindowToTop(h);
        ShowWindow(h, 5);
        SetForegroundWindow(h);
        SetActiveWindow(h);
        AttachThreadInput(cur, tid, false);
        System.Threading.Thread.Sleep(150);
        return GetForegroundWindow() == h;
    }

    public static void ClientPoint(IntPtr h, double fx, double fy, out int sx, out int sy)
    {
        RECT c;
        GetClientRect(h, out c);
        POINT p = new POINT();
        p.X = (int)(c.Right * fx);
        p.Y = (int)(c.Bottom * fy);
        ClientToScreen(h, ref p);
        sx = p.X;
        sy = p.Y;
    }

    public static void WindowPoint(IntPtr h, double fx, double fy, out int sx, out int sy)
    {
        RECT r;
        GetWindowRect(h, out r);
        sx = r.Left + (int)((r.Right - r.Left) * fx);
        sy = r.Top + (int)((r.Bottom - r.Top) * fy);
    }

    static bool IsBlank(Bitmap bmp)
    {
        Dictionary<int, int> colors = new Dictionary<int, int>();
        int stepX = Math.Max(1, bmp.Width / 24);
        int stepY = Math.Max(1, bmp.Height / 24);
        for (int y = stepY / 2; y < bmp.Height; y += stepY)
        {
            for (int x = stepX / 2; x < bmp.Width; x += stepX)
            {
                int v = bmp.GetPixel(x, y).ToArgb();
                if (!colors.ContainsKey(v)) colors[v] = 0;
                colors[v]++;
            }
        }
        return colors.Count <= 2;
    }

    public static Bitmap Capture(IntPtr hwnd, out string method, out string detail)
    {
        RECT r;
        GetWindowRect(hwnd, out r);
        int w = r.Right - r.Left;
        int h = r.Bottom - r.Top;
        if (w <= 0 || h <= 0) { method = "none"; detail = "empty window rect"; return null; }
        Bitmap bmp = new Bitmap(w, h, PixelFormat.Format32bppArgb);
        bool ok = false;
        try
        {
            using (Graphics g = Graphics.FromImage(bmp))
            {
                IntPtr hdc = g.GetHdc();
                try { ok = PrintWindow(hwnd, hdc, 2); }
                finally { g.ReleaseHdc(hdc); }
            }
        }
        catch (Exception ex) { ok = false; detail = "PrintWindow error: " + ex.Message; }
        detail = ok ? "PrintWindow(2) ok" : "PrintWindow failed";
        if (ok && !IsBlank(bmp))
        {
            method = "PrintWindow";
            return bmp;
        }
        bool blank = ok && IsBlank(bmp);
        using (Graphics g = Graphics.FromImage(bmp))
        {
            g.CopyFromScreen(r.Left, r.Top, 0, 0, new Size(w, h));
        }
        method = blank ? "CopyFromScreen (PrintWindow was blank)" : "CopyFromScreen (PrintWindow failed)";
        return bmp;
    }

    public static string Fingerprint(Bitmap bmp)
    {
        Dictionary<int, int> colors = new Dictionary<int, int>();
        int stepX = Math.Max(1, bmp.Width / 32);
        int stepY = Math.Max(1, bmp.Height / 32);
        for (int y = stepY / 2; y < bmp.Height; y += stepY)
            for (int x = stepX / 2; x < bmp.Width; x += stepX)
            {
                int v = bmp.GetPixel(x, y).ToArgb();
                if (!colors.ContainsKey(v)) colors[v] = 0;
                colors[v]++;
            }
        return bmp.Width + "x" + bmp.Height + "/" + colors.Count;
    }
}
'@
if (-not ('ShotNative' -as [type])) {
  Add-Type -TypeDefinition $nativeSource -ReferencedAssemblies System.Drawing
}
try { [void][ShotNative]::SetProcessDPIAware() } catch { Log ("DPI aware failed: " + $_.Exception.Message) }

# ------------------------------------------------------------- snapshot helper
function Get-DirSnapshot([string]$path) {
  if (-not (Test-Path -LiteralPath $path)) { return '<missing>' }
  $items = @(Get-ChildItem -LiteralPath $path -Force -ErrorAction SilentlyContinue | Sort-Object Name | ForEach-Object { $_.Name })
  if ($items.Count -eq 0) { return '<empty>' }
  return ($items -join ', ')
}

$homeData = Join-Path $env:USERPROFILE '.1t-code'
$appDataDir = Join-Path $env:APPDATA '1t-code'
$snapBefore = @{
  homeData = Get-DirSnapshot $homeData
  appData  = Get-DirSnapshot $appDataDir
}

# ----------------------------------------------------------- 1. wait for exe
Log ("Repo root: " + $RepoRoot)
Log ("Exe path:  " + $ExePath)
if (-not (Test-Path -LiteralPath $ExePath)) {
  if ($NoWait) {
    Log ("EXE NOT FOUND (no wait requested): " + $ExePath)
    Write-Host ("Hint: build the Windows app first (flutter build windows --release) and re-run. Expected: " + $ExePath)
    $logLines | Set-Content -Path (Join-Path $OutDir 'capture-log.txt') -Encoding UTF8
    exit 2
  }
  $deadline = (Get-Date).AddMinutes($WaitMinutes)
  $nextLog = Get-Date
  Log ("Exe missing; waiting up to {0} min (polling every {1} min)." -f $WaitMinutes, $PollMinutes)
  while (-not (Test-Path -LiteralPath $ExePath)) {
    if ((Get-Date) -ge $deadline) {
      Log ("EXE NOT FOUND after waiting " + $WaitMinutes + " min: " + $ExePath)
      Write-Host ("Hint: build output not found after {0} min. Build the Windows release (flutter build windows --release); expected {1}" -f $WaitMinutes, $ExePath)
      $logLines | Set-Content -Path (Join-Path $OutDir 'capture-log.txt') -Encoding UTF8
      exit 2
    }
    $now = Get-Date
    if ($now -ge $nextLog) {
      Log ("Still waiting for exe... remaining {0:N0}s" -f ($deadline - $now).TotalSeconds)
      $nextLog = $now.AddMinutes($PollMinutes)
    }
    Start-Sleep -Seconds 5
  }
  Log "Exe appeared."
}

# ----------------------------------------------------------- 2. launch isolated
New-Item -ItemType Directory -Force -Path $DataDir | Out-Null
Get-ChildItem -LiteralPath $DataDir -Force -ErrorAction SilentlyContinue | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
Log ("Data dir (isolated via ONE_T_DATA_DIR): " + $DataDir)

$oldEnv = $env:ONE_T_DATA_DIR
$oldLegacy = $env:BAOCODE_DATA_DIR
$env:ONE_T_DATA_DIR = $DataDir
Remove-Item Env:\BAOCODE_DATA_DIR -ErrorAction SilentlyContinue
$proc = $null
$exitCode = 0
try {
  $hwnd = [IntPtr]::Zero
  $winTitle = ''
  # Launch attempts: the exe can appear while the build is still copying files
  # or while another instance holds the single-instance lock; retry a few times.
  for ($attempt = 1; $attempt -le 3; $attempt++) {
    try {
      $proc = Start-Process -FilePath $ExePath -WorkingDirectory $ReleaseDir -PassThru
    } catch {
      Log ("LAUNCH FAILED: " + $_.Exception.Message)
      $logLines | Set-Content -Path (Join-Path $OutDir 'capture-log.txt') -Encoding UTF8
      exit 3
    }
    Log ("Started process pid=" + $proc.Id + " exe=" + $ExePath + " (attempt " + $attempt + ")")

    # ------------------------------------------------- 3. wait for main window
    $hwnd = [IntPtr]::Zero
    $winTitle = ''
    $winDeadline = (Get-Date).AddSeconds(120)
    $exitedEarly = $false
    while ((Get-Date) -lt $winDeadline) {
      if ($proc.HasExited) {
        Log ("Process exited early with code " + $proc.ExitCode)
        $exitedEarly = $true
        break
      }
      $wins = [ShotNative]::WindowsOf([uint32]$proc.Id)
      foreach ($w in $wins) {
        $t = [ShotNative]::TitleOf($w)
        if ($t -like ('*' + $WindowTitle + '*')) { $hwnd = $w; $winTitle = $t; break }
      }
      if ($hwnd -eq [IntPtr]::Zero -and $wins.Length -gt 0) {
        # fallback: any visible titled window of the process (log the title)
        $hwnd = $wins[0]
        $winTitle = [ShotNative]::TitleOf($hwnd)
      }
      if ($hwnd -ne [IntPtr]::Zero) { break }
      Start-Sleep -Milliseconds 500
    }
    if ($hwnd -ne [IntPtr]::Zero) { break }
    if ($exitedEarly -and $attempt -lt 3) {
      Log ("Retrying launch after early exit (another instance or build still copying); waiting 5s...")
      Start-Sleep -Seconds 5
      continue
    }
    break
  }
  if ($hwnd -eq [IntPtr]::Zero) {
    Log "NO WINDOW FOUND within 120s."
    $exitCode = 3
  } else {
    Log ("Main window hwnd=0x{0:X} title='{1}' (expected contains '{2}')" -f $hwnd.ToInt64(), $winTitle, $WindowTitle)
    if ($winTitle -notlike ('*' + $WindowTitle + '*')) { Log "WARNING: window title did not match expected title." }
    Start-Sleep -Seconds 5   # let the first Flutter frame settle
    $active = [ShotNative]::Activate($hwnd)
    Log ("Activate foreground=" + $active)
    # fix the window geometry so relative click targets are deterministic
    $fw = 0; $fh = 0
    [ShotNative]::ForceSize($hwnd, $WindowW, $WindowH, [ref]$fw, [ref]$fh)
    Start-Sleep -Milliseconds 900
    $active = [ShotNative]::Activate($hwnd)
    Log ("Window sized to {0}x{1}, foreground={2}" -f $fw, $fh, $active)
    Start-Sleep -Milliseconds 500

    function Save-Shot([string]$name, [string]$note) {
      $method = ''
      $detail = ''
      $bmp = [ShotNative]::Capture($hwnd, [ref]$method, [ref]$detail)
      if ($null -eq $bmp) {
        Log ("CAPTURE FAILED for " + $name + ": " + $detail)
        return $null
      }
      $path = Join-Path $OutDir $name
      $bmp.Save($path, [System.Drawing.Imaging.ImageFormat]::Png)
      $fp = [ShotNative]::Fingerprint($bmp)
      $size = "{0}x{1}" -f $bmp.Width, $bmp.Height
      $bmp.Dispose()
      Log ("SHOT " + $name + " [" + $size + ", " + $method + ", fp=" + $fp + "] " + $note)
      return $fp
    }

    # dismiss the startup warning dialog ("Claude Code config overridden by
    # environment") if the machine has ANTHROPIC_* variables set: Esc first,
    # then click the dialog's primary button ("Later"/'暂不处理') position.
    [ShotNative]::Tap([uint16]0x1B)
    Start-Sleep -Milliseconds 600
    $dx = 0; $dy = 0
    [ShotNative]::WindowPoint($hwnd, 0.6016, 0.7333, [ref]$dx, [ref]$dy)
    [ShotNative]::Click($dx, $dy)
    Start-Sleep -Milliseconds 1200

    # 01 launch
    $fp01 = Save-Shot '01-launch.png' 'initial main window'

    # focus the chat composer (empty-chat layout centers it): click inside
    $sx = 0; $sy = 0
    [ShotNative]::WindowPoint($hwnd, 0.572, 0.49, [ref]$sx, [ref]$sy)
    [ShotNative]::Click($sx, $sy)
    Start-Sleep -Milliseconds 700

    # 02 mode switch: Shift+Tab in composer (next chat mode)
    [ShotNative]::Chord([uint16[]]@(0x10), [uint16]0x09)   # Shift + Tab
    Start-Sleep -Milliseconds 900
    $fp02 = Save-Shot '02-mode-switch.png' 'after clicking composer + Shift+Tab (next chat mode)'

    # 03 mode picker: click the mode pill in the composer toolbar (e.g. "Ask")
    [ShotNative]::WindowPoint($hwnd, 0.316, 0.561, [ref]$sx, [ref]$sy)
    [ShotNative]::Click($sx, $sy)
    Start-Sleep -Milliseconds 1000
    $fp03 = Save-Shot '03-mode-picker.png' ("after clicking composer mode pill at " + $sx + "," + $sy)
    [ShotNative]::Tap([uint16]0x1B)   # close picker
    Start-Sleep -Milliseconds 600

    # 04 command palette: Ctrl+Shift+P
    [ShotNative]::Chord([uint16[]]@(0x11, 0x10), [uint16]0x50)   # Ctrl + Shift + P
    Start-Sleep -Milliseconds 1000
    $fp04 = Save-Shot '04-command-palette.png' 'after Ctrl+Shift+P (command palette)'
    [ShotNative]::Tap([uint16]0x1B)   # close palette
    Start-Sleep -Milliseconds 600

    # 05 settings: click the sidebar bottom-left gear "设置"
    [ShotNative]::WindowPoint($hwnd, 0.03, 0.973, [ref]$sx, [ref]$sy)
    [ShotNative]::Click($sx, $sy)
    Start-Sleep -Milliseconds 1800
    $fp05 = Save-Shot '05-settings.png' ("after clicking sidebar gear (settings) at " + $sx + "," + $sy)

    # simple change detection
    if ($fp01 -and $fp02 -and $fp01 -eq $fp02) { Log "NOTE: 02-mode-switch looks identical to 01-launch (Shift+Tab had no visible effect)." }
    if ($fp01 -and $fp03 -and $fp01 -eq $fp03) { Log "NOTE: 03-mode-picker looks identical to 01-launch (Ctrl+. had no visible effect)." }
    if ($fp01 -and $fp04 -and $fp01 -eq $fp04) { Log "NOTE: 04-command-palette looks identical to 01-launch (Ctrl+Shift+P had no visible effect)." }
    if ($fp01 -and $fp05 -and $fp01 -eq $fp05) { Log "NOTE: 05-settings looks identical to 01-launch (gear click had no visible effect)." }
  }
}
finally {
  # restore env
  if ($null -eq $oldEnv) { Remove-Item Env:\ONE_T_DATA_DIR -ErrorAction SilentlyContinue } else { $env:ONE_T_DATA_DIR = $oldEnv }
  if ($null -ne $oldLegacy) { $env:BAOCODE_DATA_DIR = $oldLegacy }

  if (-not $KeepRunning -and $null -ne $proc) {
    try {
      $proc.Refresh()
      if (-not $proc.HasExited) {
        [void]$proc.CloseMainWindow()
        Start-Sleep -Seconds 2
        $proc.Refresh()
        if (-not $proc.HasExited) { $proc.Kill() }
        Start-Sleep -Milliseconds 500
      }
      Log "App closed."
    } catch { Log ("Close error: " + $_.Exception.Message) }
  }

  $snapAfter = @{
    homeData = Get-DirSnapshot $homeData
    appData  = Get-DirSnapshot $appDataDir
  }
  Log ("Snapshot before %USERPROFILE%\.1t-code: " + $snapBefore.homeData)
  Log ("Snapshot after  %USERPROFILE%\.1t-code: " + $snapAfter.homeData)
  Log ("Snapshot before %APPDATA%\1t-code:     " + $snapBefore.appData)
  Log ("Snapshot after  %APPDATA%\1t-code:     " + $snapAfter.appData)
  if ($snapBefore.homeData -eq $snapAfter.homeData) { Log "HOME data dir unchanged." } else { Log "HOME data dir CHANGED." }
  if ($snapBefore.appData -eq $snapAfter.appData) { Log "APPDATA dir unchanged." } else { Log "APPDATA dir CHANGED." }
  $dataDirFiles = @(Get-ChildItem -LiteralPath $DataDir -Force -ErrorAction SilentlyContinue | ForEach-Object { $_.Name })
  Log ("Isolated data dir contents (" + $DataDir + "): " + ($dataDirFiles -join ', '))

  $logLines | Set-Content -Path (Join-Path $OutDir 'capture-log.txt') -Encoding UTF8
  Log ("Log written: " + (Join-Path $OutDir 'capture-log.txt'))
}
exit $exitCode
