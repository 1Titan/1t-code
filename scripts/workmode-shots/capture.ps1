#requires -Version 5.1
<#
.SYNOPSIS
  Work-mode evidence screenshots for 1t-code (Windows desktop, Flutter).
  PowerShell 5.1 / 7 compatible.

.DESCRIPTION
  Waits for a fresh release build (docs/features/work-mode/impl-build.md exists
  OR build/windows/x64/runner/Release/1t-code.exe was written after this script
  started), then launches the app with ONE_T_DATA_DIR and APPDATA isolated to
  temp folders, and captures:

    docs/features/work-mode/shots/wm-01-launch.png      initial main window
    docs/features/work-mode/shots/wm-02-mode-picker.png mode picker open
                                                        (click mode pill)
    docs/features/work-mode/shots/wm-03-work-mode.png   after picking Work
                                                        (click Work menu row)
    docs/features/work-mode/shots/wm-04-back-agent.png  back to Agent
                                                        (Shift+Tab x4)

  All input goes through SendInput (keyboard/mouse); screenshots are taken
  with PrintWindow (PW_RENDERFULLCONTENT) and fall back to CopyFromScreen when
  that is blank. A log is written to scripts/workmode-shots/capture-log.txt.

  Exit codes: 0 = captured, 2 = build not found, 3 = launch/window failure.
#>
param(
  [int]$WaitMinutes = 25,
  [int]$PollMinutes = 2,
  [switch]$NoWait,
  [string]$ExeName = '1t-code.exe',
  [string]$WindowTitle = '1t-code',
  [string]$OutDir = '',
  [string]$LogPath = '',
  [string]$RepoRoot = '',
  [int]$WindowW = 1536,
  [int]$WindowH = 1140,
  [switch]$KeepRunning
)

$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch {}

$StartTime = Get-Date

if (-not $RepoRoot) {
  $RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
}
$ReleaseDir = Join-Path $RepoRoot 'build\windows\x64\runner\Release'
$ExePath = Join-Path $ReleaseDir $ExeName
$BuildMarker = Join-Path $RepoRoot 'docs\features\work-mode\impl-build.md'
if (-not $OutDir) { $OutDir = Join-Path $RepoRoot 'docs\features\work-mode\shots' }
if (-not $LogPath) { $LogPath = Join-Path $PSScriptRoot 'capture-log.txt' }
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
New-Item -ItemType Directory -Force -Path (Split-Path -Parent $LogPath) | Out-Null

# temp root: isolated ONE_T_DATA_DIR and isolated APPDATA live under it
$TempRoot = Join-Path $env:TEMP ('1t-code-wm-shots-' + $PID)
$DataDir = Join-Path $TempRoot 'data'
$AppDataDir = Join-Path $TempRoot 'appdata'
New-Item -ItemType Directory -Force -Path $DataDir | Out-Null
New-Item -ItemType Directory -Force -Path $AppDataDir | Out-Null

$logLines = New-Object System.Collections.Generic.List[string]
function Log([string]$msg) {
  $line = ('[{0}] {1}' -f (Get-Date -Format 'HH:mm:ss'), $msg)
  Write-Host $line
  $logLines.Add($line) | Out-Null
}
function Save-Log {
  $logLines | Set-Content -Path $LogPath -Encoding UTF8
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

public static class WmShotNative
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
    public static void MoveTo(int x, int y) { SetCursorPos(x, y); }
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
        SetWindowPos(h, IntPtr.Zero, 40, 40, w, hgt, 0x0004 | 0x0002);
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
if (-not ('WmShotNative' -as [type])) {
  Add-Type -TypeDefinition $nativeSource -ReferencedAssemblies System.Drawing
}
try { [void][WmShotNative]::SetProcessDPIAware() } catch { Log ("DPI aware failed: " + $_.Exception.Message) }

function Get-DirSnapshot([string]$path) {
  if (-not (Test-Path -LiteralPath $path)) { return '<missing>' }
  $items = @(Get-ChildItem -LiteralPath $path -Force -ErrorAction SilentlyContinue | Sort-Object Name | ForEach-Object { $_.Name })
  if ($items.Count -eq 0) { return '<empty>' }
  return ($items -join ', ')
}

$homeData = Join-Path $env:USERPROFILE '.1t-code'
$realAppDataDir = Join-Path $env:APPDATA '1t-code'
$snapBefore = @{
  homeData = Get-DirSnapshot $homeData
  appData  = Get-DirSnapshot $realAppDataDir
}

function Test-FreshBuild {
  if (-not (Test-Path -LiteralPath $ExePath)) { return $false }
  if (Test-Path -LiteralPath $BuildMarker) { return $true }
  $exeTime = (Get-Item -LiteralPath $ExePath).LastWriteTime
  return ($exeTime -gt $StartTime)
}

# ----------------------------------------------------------- 1. wait for build
Log ("Repo root: " + $RepoRoot)
Log ("Exe path:  " + $ExePath)
Log ("Started at: " + $StartTime.ToString('HH:mm:ss'))
if (-not (Test-FreshBuild)) {
  if ($NoWait) {
    Log "Fresh build NOT FOUND (no wait requested)."
    Save-Log
    exit 2
  }
  $deadline = (Get-Date).AddMinutes($WaitMinutes)
  $nextLog = Get-Date
  Log ("Waiting up to {0} min (poll every {1} min) for fresh exe or impl-build.md." -f $WaitMinutes, $PollMinutes)
  while (-not (Test-FreshBuild)) {
    if ((Get-Date) -ge $deadline) {
      Log ("BUILD NOT READY after waiting " + $WaitMinutes + " min.")
      Save-Log
      exit 2
    }
    $now = Get-Date
    if ($now -ge $nextLog) {
      $exeInfo = if (Test-Path -LiteralPath $ExePath) { (Get-Item -LiteralPath $ExePath).LastWriteTime.ToString('HH:mm:ss') } else { '<missing>' }
      Log ("Still waiting... exe mtime={0}, impl-build.md={1}, remaining {2:N0}s" -f $exeInfo, (Test-Path -LiteralPath $BuildMarker), ($deadline - $now).TotalSeconds)
      $nextLog = $now.AddMinutes([Math]::Max(1, $PollMinutes))
    }
    Start-Sleep -Seconds 5
  }
  Log "Fresh build detected."
}
$exeTime = (Get-Item -LiteralPath $ExePath).LastWriteTime
Log ("Exe mtime: " + $exeTime.ToString('yyyy-MM-dd HH:mm:ss') + "; impl-build.md present: " + (Test-Path -LiteralPath $BuildMarker))

# ----------------------------------------------------------- 2. launch isolated
Log ("Isolated ONE_T_DATA_DIR: " + $DataDir)
Log ("Isolated APPDATA:       " + $AppDataDir)

$oldEnv = $env:ONE_T_DATA_DIR
$oldLegacy = $env:BAOCODE_DATA_DIR
$oldAppData = $env:APPDATA
$env:ONE_T_DATA_DIR = $DataDir
Remove-Item Env:\BAOCODE_DATA_DIR -ErrorAction SilentlyContinue
$env:APPDATA = $AppDataDir
$proc = $null
$exitCode = 0
try {
  $hwnd = [IntPtr]::Zero
  $winTitle = ''
  for ($attempt = 1; $attempt -le 3; $attempt++) {
    try {
      $proc = Start-Process -FilePath $ExePath -WorkingDirectory $ReleaseDir -PassThru
    } catch {
      Log ("LAUNCH FAILED: " + $_.Exception.Message)
      $exitCode = 3
      break
    }
    Log ("Started process pid=" + $proc.Id + " (attempt " + $attempt + ")")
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
      $wins = [WmShotNative]::WindowsOf([uint32]$proc.Id)
      foreach ($w in $wins) {
        $t = [WmShotNative]::TitleOf($w)
        if ($t -like ('*' + $WindowTitle + '*')) { $hwnd = $w; $winTitle = $t; break }
      }
      if ($hwnd -eq [IntPtr]::Zero -and $wins.Length -gt 0) {
        $hwnd = $wins[0]
        $winTitle = [WmShotNative]::TitleOf($hwnd)
      }
      if ($hwnd -ne [IntPtr]::Zero) { break }
      Start-Sleep -Milliseconds 500
    }
    if ($hwnd -ne [IntPtr]::Zero) { break }
    if ($exitedEarly -and $attempt -lt 3) {
      Log "Retrying launch after early exit; waiting 5s..."
      Start-Sleep -Seconds 5
      continue
    }
    break
  }
  if ($hwnd -eq [IntPtr]::Zero) {
    Log "NO WINDOW FOUND within 120s."
    $exitCode = 3
  } else {
    Log ("Main window hwnd=0x{0:X} title='{1}'" -f $hwnd.ToInt64(), $winTitle)
    Start-Sleep -Seconds 6
    $active = [WmShotNative]::Activate($hwnd)
    Log ("Activate foreground=" + $active)
    $fw = 0; $fh = 0
    [WmShotNative]::ForceSize($hwnd, $WindowW, $WindowH, [ref]$fw, [ref]$fh)
    Start-Sleep -Milliseconds 900
    $active = [WmShotNative]::Activate($hwnd)
    Log ("Window sized to {0}x{1}, foreground={2}" -f $fw, $fh, $active)
    Start-Sleep -Milliseconds 800

    function Save-Shot([string]$name, [string]$note) {
      $method = ''
      $detail = ''
      $bmp = [WmShotNative]::Capture($hwnd, [ref]$method, [ref]$detail)
      if ($null -eq $bmp) {
        Log ("CAPTURE FAILED for " + $name + ": " + $detail)
        return $null
      }
      $path = Join-Path $OutDir $name
      $bmp.Save($path, [System.Drawing.Imaging.ImageFormat]::Png)
      $fp = [WmShotNative]::Fingerprint($bmp)
      $size = "{0}x{1}" -f $bmp.Width, $bmp.Height
      $bmp.Dispose()
      Log ("SHOT " + $name + " [" + $size + ", " + $method + ", fp=" + $fp + "] " + $note)
      return $fp
    }

    # Dismiss the startup dialog about Claude Code config being overridden
    # (shown when ANTHROPIC_* env vars are set): Esc, then click the dialog's
    # "Later" button position.
    [WmShotNative]::Tap([uint16]0x1B)
    Start-Sleep -Milliseconds 600
    $dx = 0; $dy = 0
    [WmShotNative]::WindowPoint($hwnd, 0.6016, 0.7333, [ref]$dx, [ref]$dy)
    [WmShotNative]::Click($dx, $dy)
    Start-Sleep -Milliseconds 1200
    [WmShotNative]::Tap([uint16]0x1B)
    Start-Sleep -Milliseconds 400

    # wm-01: initial main window
    $fp01 = Save-Shot 'wm-01-launch.png' 'initial main window (fresh isolated data dir)'

    # wm-02: open the mode picker by clicking the mode pill in the composer
    # toolbar. The toolbar now starts with the kernel picker ("Claude Code"),
    # then the mode pill ("Agent"), so the mode pill sits at x ~0.422 (measured
    # from wm-01-launch.png: pill spans x 583..713, y 626..658 at 1536x1140).
    $px = 0; $py = 0
    [WmShotNative]::WindowPoint($hwnd, 0.422, 0.563, [ref]$px, [ref]$py)
    [WmShotNative]::Click($px, $py)
    Start-Sleep -Milliseconds 1100
    $fp02 = Save-Shot 'wm-02-mode-picker.png' ("after clicking mode pill at " + $px + "," + $py)

    # pick Work: click the Work row (2nd row, icon + label) in the open picker
    # menu. The popup floats above the pill; from wm-02-mode-picker.png the
    # Work row spans x 605..970, y 373..430 at 1536x1140 -> click (784, 402)
    # = (0.5104, 0.3526). (ArrowDown+Enter proved unreliable in the real app:
    # pressing keys right after clicking the pill did not move the menu
    # highlight, so the picker stayed on Agent.)
    $wx = 0; $wy = 0
    [WmShotNative]::WindowPoint($hwnd, 0.5104, 0.3526, [ref]$wx, [ref]$wy)
    [WmShotNative]::Click($wx, $wy)
    Start-Sleep -Milliseconds 1300
    $fp03 = Save-Shot 'wm-03-work-mode.png' ("after clicking the Work row in the mode picker at " + $wx + "," + $wy)

    # back to Agent: focus the composer input (placeholder text area), then
    # Shift+Tab four times (Work -> Ask -> Plan -> Orchestrator -> Agent).
    $ix = 0; $iy = 0
    [WmShotNative]::WindowPoint($hwnd, 0.39, 0.494, [ref]$ix, [ref]$iy)
    [WmShotNative]::Click($ix, $iy)
    Start-Sleep -Milliseconds 700
    for ($i = 1; $i -le 4; $i++) {
      [WmShotNative]::Chord([uint16[]]@(0x10), [uint16]0x09)   # Shift + Tab
      Start-Sleep -Milliseconds 550
    }
    Start-Sleep -Milliseconds 800
    # park the pointer over empty space so no menu/title-bar hover highlight
    # shows in the capture
    $hx = 0; $hy = 0
    [WmShotNative]::WindowPoint($hwnd, 0.8, 0.85, [ref]$hx, [ref]$hy)
    [WmShotNative]::MoveTo($hx, $hy)
    Start-Sleep -Milliseconds 400
    $fp04 = Save-Shot 'wm-04-back-agent.png' 'after focusing composer + Shift+Tab x4 (Work -> Ask -> Plan -> Orchestrator -> Agent)'

    if ($fp01 -and $fp02 -and $fp01 -eq $fp02) { Log "NOTE: wm-02 looks identical to wm-01 (mode picker click had no visible effect)." }
    if ($fp02 -and $fp03 -and $fp02 -eq $fp03) { Log "NOTE: wm-03 looks identical to wm-02 (Work selection had no visible effect)." }
    if ($fp01 -and $fp04 -and $fp01 -eq $fp04) { Log "NOTE: wm-04 looks identical to wm-01 (back to Agent)." }
  }
}
finally {
  if ($null -eq $oldEnv) { Remove-Item Env:\ONE_T_DATA_DIR -ErrorAction SilentlyContinue } else { $env:ONE_T_DATA_DIR = $oldEnv }
  if ($null -ne $oldLegacy) { $env:BAOCODE_DATA_DIR = $oldLegacy }
  if ($null -eq $oldAppData) { Remove-Item Env:\APPDATA -ErrorAction SilentlyContinue } else { $env:APPDATA = $oldAppData }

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
    appData  = Get-DirSnapshot $realAppDataDir
  }
  Log ("Snapshot before %USERPROFILE%\.1t-code: " + $snapBefore.homeData)
  Log ("Snapshot after  %USERPROFILE%\.1t-code: " + $snapAfter.homeData)
  Log ("Snapshot before %APPDATA%\1t-code:     " + $snapBefore.appData)
  Log ("Snapshot after  %APPDATA%\1t-code:     " + $snapAfter.appData)
  if ($snapBefore.homeData -eq $snapAfter.homeData) { Log "HOME data dir unchanged." } else { Log "HOME data dir CHANGED." }
  if ($snapBefore.appData -eq $snapAfter.appData) { Log "APPDATA dir unchanged." } else { Log "APPDATA dir CHANGED." }
  $dataFiles = @(Get-ChildItem -LiteralPath $DataDir -Force -ErrorAction SilentlyContinue | ForEach-Object { $_.Name })
  Log ("Isolated data dir contents: " + ($dataFiles -join ', '))
  $appDataFiles = @(Get-ChildItem -LiteralPath $AppDataDir -Force -ErrorAction SilentlyContinue | ForEach-Object { $_.Name })
  Log ("Isolated APPDATA contents:  " + ($appDataFiles -join ', '))
  Save-Log
  Log ("Log written: " + $LogPath)
}
exit $exitCode
