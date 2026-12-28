#requires -Version 5.1
<#
.SYNOPSIS
  真实桌面自动化截图脚本（1t-code GUI v3 改版）。

.DESCRIPTION
  启动已构建的 Windows release 可执行文件 one_t_code_gui.exe，使用隔离的
  ONE_T_HOME 与临时工作目录，通过 Win32 API 将窗口前置并校验前台窗口确属
  目标进程，再裁剪窗口可见区域截图；用真实键盘/鼠标输入驱动应用，逐个场景
  输出 PNG 到 gui/docs/screenshots/after/v3/real/。

  v3 修复点：
  - 每次截图/输入前强制 SetForegroundWindow + ShowWindow，并用
    GetForegroundWindow + GetWindowText + PID 校验前台窗口属于目标进程，
    失败重试 3 次后抛错（避免抓到浏览器等其他窗口）。
  - 主题切换改为点击侧栏底部三态主题控件中的「深色」选项（按客户区逻辑
    尺寸从底部定位），点击后轮询沙箱 settings.json 断言 theme == "dark"，
    并比较深色/浅色截图的平均亮度确认画面确实变暗。
  - 输出目录默认为 gui/docs/screenshots/after/v3/real，不覆盖历史基线。

.PARAMETER Scenes
  要执行的场景名（逗号分隔），或 all（默认全部）。

.PARAMETER OutDir
  截图输出目录，默认 gui/docs/screenshots/after/v3/real。

.EXAMPLE
  powershell.exe -NoProfile -ExecutionPolicy Bypass -File gui\tool\screenshots\capture.ps1
#>
param(
  [string]$Scenes = 'all',
  [string]$OutDir = ''
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version 2.0

# ---------------------------------------------------------------------------
# 路径与基础设置
# ---------------------------------------------------------------------------
$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$GuiDir = (Resolve-Path (Join-Path $ScriptDir '..\..')).Path
$RepoRoot = (Resolve-Path (Join-Path $GuiDir '..')).Path
$ExePath = Join-Path $GuiDir 'build\windows\x64\runner\Release\one_t_code_gui.exe'
if ([string]::IsNullOrWhiteSpace($OutDir)) {
  $OutDir = Join-Path $GuiDir 'docs\screenshots\after\v3\real'
}
if (-not (Test-Path $OutDir)) { New-Item -ItemType Directory -Path $OutDir -Force | Out-Null }
$OutDir = (Resolve-Path $OutDir).Path
$LogPath = Join-Path $OutDir 'capture-log.txt'

$WindowTitle = '1t-code'
$SceneLog = New-Object System.Collections.ArrayList

# ---------------------------------------------------------------------------
# 日志
# ---------------------------------------------------------------------------
function Write-Log {
  param([string]$Message, [string]$Level = 'INFO')
  $line = '[{0}] [{1}] {2}' -f (Get-Date -Format 'HH:mm:ss.fff'), $Level, $Message
  Write-Host $line
  Add-Content -Path $LogPath -Value $line -Encoding UTF8
}

# ---------------------------------------------------------------------------
# P/Invoke：DPI 感知、窗口枚举、前台置顶、键鼠输入、DWM 边界
# ---------------------------------------------------------------------------
Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
using System.Text;

public static class ShotWin32 {
  public delegate bool EnumWindowsProc(IntPtr hWnd, IntPtr lParam);

  [StructLayout(LayoutKind.Sequential)]
  public struct RECT { public int Left, Top, Right, Bottom; }

  [StructLayout(LayoutKind.Sequential)]
  public struct POINT { public int X, Y; }

  [StructLayout(LayoutKind.Sequential)]
  public struct KEYBDINPUT {
    public ushort wVk; public ushort wScan; public uint dwFlags;
    public uint time; public IntPtr dwExtraInfo;
  }
  [StructLayout(LayoutKind.Sequential)]
  public struct MOUSEINPUT {
    public int dx; public int dy; public uint mouseData; public uint dwFlags;
    public uint time; public IntPtr dwExtraInfo;
  }
  [StructLayout(LayoutKind.Explicit)]
  public struct INPUTUNION {
    [FieldOffset(0)] public KEYBDINPUT ki;
    [FieldOffset(0)] public MOUSEINPUT mi;
  }
  [StructLayout(LayoutKind.Sequential)]
  public struct INPUT { public uint type; public INPUTUNION u; }

  [DllImport("user32.dll", SetLastError = true)]
  public static extern uint SendInput(uint n, INPUT[] inputs, int size);
  [DllImport("user32.dll")] public static extern uint MapVirtualKey(uint code, uint mapType);

  // 真实虚拟键输入：附带扫描码（Flutter Windows 嵌入层按扫描码映射物理键）。
  public static uint KeyVk(ushort vk, bool up) {
    var inp = new INPUT[1];
    inp[0].type = 1;
    inp[0].u.ki.wVk = vk;
    inp[0].u.ki.wScan = (ushort)MapVirtualKey(vk, 0);
    inp[0].u.ki.dwFlags = up ? 2u : 0u;
    return SendInput(1, inp, Marshal.SizeOf(typeof(INPUT)));
  }
  // Unicode 字符输入（KEYEVENTF_UNICODE），等价于用户逐字符键入（绕过输入法组合）。
  public static uint KeyUni(char ch, bool up) {
    var inp = new INPUT[1];
    inp[0].type = 1;
    inp[0].u.ki.wVk = 0;
    inp[0].u.ki.wScan = ch;
    inp[0].u.ki.dwFlags = 4u | (up ? 2u : 0u);
    return SendInput(1, inp, Marshal.SizeOf(typeof(INPUT)));
  }

  [DllImport("user32.dll")] public static extern bool SetProcessDpiAwarenessContext(IntPtr value);
  [DllImport("user32.dll")] public static extern bool EnumWindows(EnumWindowsProc cb, IntPtr lParam);
  [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr hWnd, out uint pid);
  [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr hWnd);
  [DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern int GetWindowText(IntPtr hWnd, StringBuilder sb, int max);
  [DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern int GetClassName(IntPtr hWnd, StringBuilder sb, int max);
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr hWnd, out RECT r);
  [DllImport("user32.dll")] public static extern bool GetClientRect(IntPtr hWnd, out RECT r);
  [DllImport("user32.dll")] public static extern bool ClientToScreen(IntPtr hWnd, ref POINT p);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr hWnd, int cmd);
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr hWnd);
  [DllImport("user32.dll")] public static extern bool BringWindowToTop(IntPtr hWnd);
  [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
  [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
  [DllImport("user32.dll")] public static extern void mouse_event(uint flags, uint dx, uint dy, uint data, UIntPtr extra);
  [DllImport("user32.dll")] public static extern void keybd_event(byte vk, byte scan, uint flags, UIntPtr extra);
  [DllImport("user32.dll")] public static extern bool AttachThreadInput(uint idAttach, uint idAttachTo, bool attach);
  [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
  [DllImport("user32.dll")] public static extern uint GetDpiForWindow(IntPtr hWnd);
  [DllImport("kernel32.dll")] public static extern uint GetCurrentThreadId();
  [DllImport("dwmapi.dll")] public static extern int DwmGetWindowAttribute(IntPtr hwnd, int attr, out RECT r, int size);
  // 窗口自身内容抓取（PW_RENDERFULLCONTENT = 2），不受其它置顶/重叠窗口影响。
  [DllImport("user32.dll")] public static extern bool PrintWindow(IntPtr hwnd, IntPtr hdc, uint flags);
}
'@

# 必须在任何屏幕/窗口坐标 API 之前声明 DPI 感知，否则 150% 缩放下坐标被虚拟化。
try { [ShotWin32]::SetProcessDpiAwarenessContext([IntPtr](-4)) | Out-Null } catch { }
try { [ShotWin32]::SetProcessDPIAware() | Out-Null } catch { }

try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch { }
Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName System.Windows.Forms

# ---------------------------------------------------------------------------
# 输入辅助（虚拟键 / 鼠标 / 剪贴板）
# ---------------------------------------------------------------------------
$VK = @{
  CONTROL = 0x11; SHIFT = 0x10; MENU = 0x12; RETURN = 0x0D; ESCAPE = 0x1B;
  TAB = 0x09; SPACE = 0x20; BACK = 0x08; DELETE = 0x2E;
  V = 0x56; K = 0x4B; B = 0x42; N = 0x4E; G = 0x47; O = 0x4F; L = 0x4C; A = 0x41;
  COMMA = 0xBC; PERIOD = 0xBE;
}

function Send-KeyDown([byte]$keyCode) { [ShotWin32]::KeyVk([uint16]$keyCode, $false) | Out-Null }
function Send-KeyUp([byte]$keyCode) { [ShotWin32]::KeyVk([uint16]$keyCode, $true) | Out-Null }
function Send-KeyTap([byte]$keyCode) {
  Send-KeyDown $keyCode
  Start-Sleep -Milliseconds 40
  Send-KeyUp $keyCode
}
function Send-Combo([byte]$modifier, [byte]$keyCode) {
  Send-KeyDown $modifier
  Start-Sleep -Milliseconds 40
  Send-KeyDown $keyCode
  Start-Sleep -Milliseconds 50
  Send-KeyUp $keyCode
  Start-Sleep -Milliseconds 30
  Send-KeyUp $modifier
  Start-Sleep -Milliseconds 80
}
function Send-Ctrl([byte]$keyCode) { Send-Combo ([byte]$VK.CONTROL) $keyCode }

# 逐字符 Unicode 键入（中文可直接输入，无需剪贴板与输入法）。
function Send-TypeText {
  param([string]$Text, [int]$CharDelayMs = 25)
  foreach ($ch in $Text.ToCharArray()) {
    [ShotWin32]::KeyUni($ch, $false) | Out-Null
    Start-Sleep -Milliseconds 15
    [ShotWin32]::KeyUni($ch, $true) | Out-Null
    Start-Sleep -Milliseconds $CharDelayMs
  }
  Start-Sleep -Milliseconds 250
}

function Invoke-Click {
  param([int]$X, [int]$Y, [int]$HoldMs = 60)
  [ShotWin32]::SetCursorPos($X, $Y) | Out-Null
  Start-Sleep -Milliseconds 120
  [ShotWin32]::mouse_event(0x0002, 0, 0, 0, [UIntPtr]::Zero)  # LEFTDOWN
  Start-Sleep -Milliseconds $HoldMs
  [ShotWin32]::mouse_event(0x0004, 0, 0, 0, [UIntPtr]::Zero)  # LEFTUP
  Start-Sleep -Milliseconds 250
}

# ---------------------------------------------------------------------------
# 窗口辅助
# ---------------------------------------------------------------------------
function Get-WindowTitleText {
  param([IntPtr]$Handle)
  $sb = New-Object System.Text.StringBuilder 256
  [ShotWin32]::GetWindowText($Handle, $sb, 256) | Out-Null
  return $sb.ToString()
}

function Get-WindowPid {
  param([IntPtr]$Handle)
  $procId = [uint32]0
  [ShotWin32]::GetWindowThreadProcessId($Handle, [ref]$procId) | Out-Null
  return $procId
}

function Get-WindowsForProcess {
  param([int]$ProcessId)
  $script:EnumPid = $ProcessId
  $script:EnumFound = New-Object System.Collections.ArrayList
  $callback = [ShotWin32+EnumWindowsProc]{
    param([IntPtr]$hWnd, [IntPtr]$lParam)
    $procId = [uint32]0
    [ShotWin32]::GetWindowThreadProcessId($hWnd, [ref]$procId) | Out-Null
    if ($procId -eq [uint32]$script:EnumPid -and [ShotWin32]::IsWindowVisible($hWnd)) {
      $sb = New-Object System.Text.StringBuilder 256
      [ShotWin32]::GetWindowText($hWnd, $sb, 256) | Out-Null
      $cls = New-Object System.Text.StringBuilder 256
      [ShotWin32]::GetClassName($hWnd, $cls, 256) | Out-Null
      $rect = New-Object ShotWin32+RECT
      [ShotWin32]::GetWindowRect($hWnd, [ref]$rect) | Out-Null
      $w = $rect.Right - $rect.Left
      $h = $rect.Bottom - $rect.Top
      if ($w -gt 100 -and $h -gt 100) {
        $null = $script:EnumFound.Add([pscustomobject]@{
          Handle = $hWnd; Title = $sb.ToString(); Class = $cls.ToString()
          Left = $rect.Left; Top = $rect.Top; Width = $w; Height = $h
        })
      }
    }
    return $true
  }
  [ShotWin32]::EnumWindows($callback, [IntPtr]::Zero) | Out-Null
  return $script:EnumFound
}

function Wait-AppWindow {
  param([System.Diagnostics.Process]$Process, [int]$TimeoutSec = 30)
  $deadline = (Get-Date).AddSeconds($TimeoutSec)
  while ((Get-Date) -lt $deadline) {
    if ($Process.HasExited) { throw "应用进程已提前退出（exit code $($Process.ExitCode)）" }
    $wins = Get-WindowsForProcess -ProcessId $Process.Id
    $match = $wins | Where-Object { $_.Title -eq $WindowTitle } | Select-Object -First 1
    if ($null -ne $match) { return $match }
    Start-Sleep -Milliseconds 250
  }
  throw "等待窗口 '$WindowTitle' 超时（${TimeoutSec}s）"
}

function Set-WindowForeground {
  param([IntPtr]$Handle)
  [ShotWin32]::ShowWindow($Handle, 9) | Out-Null   # SW_RESTORE
  [ShotWin32]::ShowWindow($Handle, 5) | Out-Null   # SW_SHOW
  [ShotWin32]::BringWindowToTop($Handle) | Out-Null
  $fg = [ShotWin32]::GetForegroundWindow()
  $fgPid = [uint32]0
  $fgThread = [ShotWin32]::GetWindowThreadProcessId($fg, [ref]$fgPid)
  $curThread = [ShotWin32]::GetCurrentThreadId()
  [ShotWin32]::AttachThreadInput($curThread, $fgThread, $true) | Out-Null
  [ShotWin32]::SetForegroundWindow($Handle) | Out-Null
  [ShotWin32]::AttachThreadInput($curThread, $fgThread, $false) | Out-Null
  Start-Sleep -Milliseconds 150
  if ([ShotWin32]::GetForegroundWindow() -ne $Handle) {
    # 前台锁兜底：模拟一次 Alt 键再置顶。
    Send-KeyTap ([byte]$VK.MENU)
    Start-Sleep -Milliseconds 80
    [ShotWin32]::SetForegroundWindow($Handle) | Out-Null
    Start-Sleep -Milliseconds 120
  }
  return ([ShotWin32]::GetForegroundWindow() -eq $Handle)
}

# 校验当前前台窗口就是目标进程的「1t-code」窗口；最多尝试 3 次，失败抛错。
function Assert-AppForeground {
  param([IntPtr]$Handle, [string]$Phase = '')
  for ($attempt = 1; $attempt -le 3; $attempt++) {
    if (Set-WindowForeground -Handle $Handle) {
      $fg = [ShotWin32]::GetForegroundWindow()
      $title = Get-WindowTitleText -Handle $fg
      $fgPid = Get-WindowPid -Handle $fg
      $expectedPid = if ($null -ne $script:ActiveProcess) { $script:ActiveProcess.Id } else { $fgPid }
      if ($fg -eq $Handle -and $title -eq $WindowTitle -and $fgPid -eq $expectedPid) {
        Write-Log ("前台校验通过（{0}）：handle={1} 标题='{2}' pid={3} 尝试={4}" -f $Phase, $fg, $title, $fgPid, $attempt)
        return
      }
      Write-Log ("前台校验不匹配（{0}，第 {1} 次）：fg={2} handle={3} 标题='{4}' pid={5} 期望 pid={6}" -f $Phase, $attempt, $fg, $Handle, $title, $fgPid, $expectedPid) 'WARN'
    } else {
      Write-Log ("置前失败（{0}，第 {1} 次）：foreground={2}" -f $Phase, $attempt, [ShotWin32]::GetForegroundWindow()) 'WARN'
    }
    Start-Sleep -Milliseconds 350
  }
  throw "前台窗口校验失败（$Phase）：无法将 1t-code 窗口置为前台（重试 3 次）"
}

function Get-VisibleWindowRect {
  param([IntPtr]$Handle)
  $r = New-Object ShotWin32+RECT
  # DWMWA_EXTENDED_FRAME_BOUNDS = 9：去掉 Win10/11 透明缩放边框，得到真实可见区域。
  $hr = [ShotWin32]::DwmGetWindowAttribute($Handle, 9, [ref]$r, [System.Runtime.InteropServices.Marshal]::SizeOf($r))
  if ($hr -ne 0) { [ShotWin32]::GetWindowRect($Handle, [ref]$r) | Out-Null }
  return $r
}

function Get-ClientOrigin {
  param([IntPtr]$Handle)
  $p = New-Object ShotWin32+POINT
  $p.X = 0; $p.Y = 0
  [ShotWin32]::ClientToScreen($Handle, [ref]$p) | Out-Null
  $cr = New-Object ShotWin32+RECT
  [ShotWin32]::GetClientRect($Handle, [ref]$cr) | Out-Null
  return [pscustomobject]@{
    Left = $p.X; Top = $p.Y
    Width = $cr.Right - $cr.Left; Height = $cr.Bottom - $cr.Top
  }
}

function Get-DpiScale {
  param([IntPtr]$Handle)
  $dpi = 96.0
  try {
    $d = [ShotWin32]::GetDpiForWindow($Handle)
    if ($d -gt 0) { $dpi = [double]$d }
  } catch { }
  return ([pscustomobject]@{ Dpi = $dpi; Scale = ($dpi / 96.0) })
}

# 客户区逻辑尺寸（Flutter 逻辑像素），用于按底部/比例定位。
function Get-ClientLogicalSize {
  param([IntPtr]$Handle)
  $origin = Get-ClientOrigin -Handle $Handle
  $dpi = Get-DpiScale -Handle $Handle
  return [pscustomobject]@{
    Width = $origin.Width / $dpi.Scale
    Height = $origin.Height / $dpi.Scale
    Scale = $dpi.Scale
  }
}

function Save-WindowScreenshot {
  param([IntPtr]$Handle, [string]$Path)
  $rect = Get-VisibleWindowRect -Handle $Handle
  $screen = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
  $left = [Math]::Max($rect.Left, $screen.Left)
  $top = [Math]::Max($rect.Top, $screen.Top)
  $right = [Math]::Min($rect.Right, $screen.Right)
  $bottom = [Math]::Min($rect.Bottom, $screen.Bottom)
  $w = $right - $left
  $h = $bottom - $top
  if ($w -le 0 -or $h -le 0) { throw "窗口矩形无效：$($rect.Left),$($rect.Top) - $($rect.Right),$($rect.Bottom)" }
  $bmp = New-Object System.Drawing.Bitmap $w, $h
  $gfx = [System.Drawing.Graphics]::FromImage($bmp)
  $mode = 'PrintWindow'
  try {
    # 首选 PrintWindow(PW_RENDERFULLCONTENT)：只绘制目标窗口自身内容，
    # 即使桌面上有其它置顶窗口遮挡也不会抓错（上一轮抓到其它应用页面的根因）。
    $hdc = $gfx.GetHdc()
    $ok = $false
    try {
      $ok = [ShotWin32]::PrintWindow($Handle, $hdc, 2)
    } finally {
      $gfx.ReleaseHdc($hdc)
    }
    if (-not $ok) {
      $mode = 'CopyFromScreen'
      $gfx.CopyFromScreen($left, $top, 0, 0, (New-Object System.Drawing.Size $w, $h))
    }
    $bmp.Save($Path, [System.Drawing.Imaging.ImageFormat]::Png)
  } finally {
    $gfx.Dispose()
    $bmp.Dispose()
  }
  Write-Log ("抓屏方式：{0}" -f $mode)
  return [pscustomobject]@{ Path = $Path; Left = $left; Top = $top; Width = $w; Height = $h; Mode = $mode }
}

# ---------------------------------------------------------------------------
# 应用生命周期
# ---------------------------------------------------------------------------
$script:ActiveProcess = $null
$script:SandboxRoot = Join-Path $env:TEMP ('one_t_gui_shots_' + (Get-Date -Format 'yyyyMMdd_HHmmss'))
$script:OneTHome = Join-Path $script:SandboxRoot 'home'
$script:WorkDir = Join-Path $script:SandboxRoot 'work'
$script:SavedApiKeys = @{}

function Initialize-Sandbox {
  New-Item -ItemType Directory -Path $script:OneTHome -Force | Out-Null
  New-Item -ItemType Directory -Path $script:WorkDir -Force | Out-Null
  Write-Log "隔离沙箱：$script:SandboxRoot（ONE_T_HOME=$script:OneTHome）"
}

function Set-ChildEnv {
  param([string]$OneTHome, [bool]$StripApiKeys)
  $env:ONE_T_HOME = $OneTHome
  foreach ($name in @('ANTHROPIC_API_KEY', 'OPENAI_API_KEY', 'ONE_T_API_KEY')) {
    if (-not $script:SavedApiKeys.ContainsKey($name)) {
      $script:SavedApiKeys[$name] = [Environment]::GetEnvironmentVariable($name, 'Process')
    }
    if ($StripApiKeys) {
      [Environment]::SetEnvironmentVariable($name, $null, 'Process')
    } else {
      $old = $script:SavedApiKeys[$name]
      if ($null -ne $old) { [Environment]::SetEnvironmentVariable($name, $old, 'Process') }
    }
  }
}

function Restore-ChildEnv {
  foreach ($name in @('ANTHROPIC_API_KEY', 'OPENAI_API_KEY', 'ONE_T_API_KEY')) {
    if ($script:SavedApiKeys.ContainsKey($name)) {
      [Environment]::SetEnvironmentVariable($name, $script:SavedApiKeys[$name], 'Process')
    }
  }
  [Environment]::SetEnvironmentVariable('ONE_T_HOME', $script:SavedOneTHome, 'Process')
}

function Write-SettingsJson {
  param([string]$HomeDir, [string]$Theme = 'light')
  $json = '{"provider":"mock","model":"mock-1","theme":"' + $Theme + '"}'
  $path = Join-Path $HomeDir 'settings.json'
  [System.IO.File]::WriteAllText($path, $json, (New-Object System.Text.UTF8Encoding($false)))
}

function Get-SavedTheme {
  param([string]$HomeDir)
  $path = Join-Path $HomeDir 'settings.json'
  if (-not (Test-Path $path)) { return '' }
  try {
    $raw = [System.IO.File]::ReadAllText($path)
    $obj = $raw | ConvertFrom-Json
    return [string]$obj.theme
  } catch {
    return ''
  }
}

function Wait-SavedTheme {
  param([string]$HomeDir, [string]$Expected, [int]$TimeoutMs = 5000)
  $deadline = (Get-Date).AddMilliseconds($TimeoutMs)
  $last = ''
  while ((Get-Date) -lt $deadline) {
    $last = Get-SavedTheme -HomeDir $HomeDir
    if ($last -eq $Expected) { return $true }
    Start-Sleep -Milliseconds 150
  }
  Write-Log ("等待 theme=$Expected 超时，当前 settings.json theme='$last'" ) 'WARN'
  return $false
}

function Start-OneTApp {
  param([string]$OneTHome, [string]$WorkDir, [switch]$StripApiKeys)
  if (-not (Test-Path $ExePath)) { throw "找不到构建产物：$ExePath" }
  Set-ChildEnv -OneTHome $OneTHome -StripApiKeys ([bool]$StripApiKeys)
  $proc = Start-Process -FilePath $ExePath -WorkingDirectory $WorkDir -PassThru
  $script:ActiveProcess = $proc
  Start-Sleep -Milliseconds 300
  $win = Wait-AppWindow -Process $proc -TimeoutSec 30
  Start-Sleep -Milliseconds 1200  # 等待首帧渲染与 bootstrap 完成
  $win = Wait-AppWindow -Process $proc -TimeoutSec 5
  [void](Set-WindowForeground -Handle $win.Handle)
  Start-Sleep -Milliseconds 400
  $win = Get-WindowsForProcess -ProcessId $proc.Id | Where-Object { $_.Title -eq $WindowTitle } | Select-Object -First 1
  Assert-AppForeground -Handle $win.Handle -Phase '启动'
  Write-Log ("应用已启动 PID={0} 窗口 Handle={1} 标题='{2}' 区域={3},{4} {5}x{6}" -f $proc.Id, $win.Handle, $win.Title, $win.Left, $win.Top, $win.Width, $win.Height)
  return $win
}

function Stop-OneTApp {
  param([int]$WaitMs = 300)
  $proc = $script:ActiveProcess
  if ($null -eq $proc) { return }
  try {
    if (-not $proc.HasExited) {
      Stop-Process -Id $proc.Id -Force -ErrorAction SilentlyContinue
      $proc.WaitForExit(5000) | Out-Null
      Write-Log "已结束进程 PID=$($proc.Id)"
    }
  } catch {
    Write-Log "停止进程异常：$($_.Exception.Message)" 'WARN'
  }
  $script:ActiveProcess = $null
  Start-Sleep -Milliseconds $WaitMs
}

# 逻辑坐标（Flutter 逻辑像素，相对客户区左上角）→ 物理屏幕坐标点击
function Click-ClientLogical {
  param([IntPtr]$Handle, [double]$LogicalX, [double]$LogicalY)
  $origin = Get-ClientOrigin -Handle $Handle
  $dpi = Get-DpiScale -Handle $Handle
  $x = [int]($origin.Left + $LogicalX * $dpi.Scale)
  $y = [int]($origin.Top + $LogicalY * $dpi.Scale)
  Write-Log ("点击客户端逻辑坐标 ({0},{1}) → 物理 ({2},{3})，DPI={4} 缩放={5}，客户端 {6}x{7} @({8},{9})" -f $LogicalX, $LogicalY, $x, $y, $dpi.Dpi, $dpi.Scale, $origin.Width, $origin.Height, $origin.Left, $origin.Top)
  Assert-AppForeground -Handle $Handle -Phase '点击前'
  Invoke-Click -X $x -Y $y
}

function Record-Scene {
  param([string]$Name, [string]$File, [bool]$Reachable, [bool]$Success, [string]$Note)
  $entry = [pscustomobject]@{ Scene = $Name; File = $File; Reachable = $Reachable; Success = $Success; Note = $Note }
  $null = $SceneLog.Add($entry)
  Write-Log ("场景 {0}：文件={1} 可达={2} 成功={3} 备注={4}" -f $Name, $File, $Reachable, $Success, $Note)
}

function Invoke-Screenshot {
  param([IntPtr]$Handle, [string]$File)
  Assert-AppForeground -Handle $Handle -Phase "截图 $File"
  $path = Join-Path $OutDir $File
  if (Test-Path $path) { Remove-Item $path -Force }
  # 前台校验后再确认一次，避免置前与抓屏之间焦点被抢走。
  if ([ShotWin32]::GetForegroundWindow() -ne $Handle) {
    Assert-AppForeground -Handle $Handle -Phase "截图复核 $File"
  }
  Start-Sleep -Milliseconds 120
  $info = Save-WindowScreenshot -Handle $Handle -Path $path
  Write-Log ("截图 {0}：{1}x{2} @({3},{4})，{5} 字节" -f $File, $info.Width, $info.Height, $info.Left, $info.Top, (Get-Item $path).Length)
  return $info
}

# 截图平均亮度（0-255，采样步长 8px）。
function Get-ImageAverageLuminance {
  param([string]$Path)
  $bmp = New-Object System.Drawing.Bitmap $Path
  try {
    $w = $bmp.Width; $h = $bmp.Height
    $sum = 0.0; $count = 0
    for ($y = 0; $y -lt $h; $y += 8) {
      for ($x = 0; $x -lt $w; $x += 8) {
        $c = $bmp.GetPixel($x, $y)
        $sum += 0.2126 * $c.R + 0.7152 * $c.G + 0.0722 * $c.B
        $count++
      }
    }
    return ($sum / [Math]::Max($count, 1))
  } finally {
    $bmp.Dispose()
  }
}

# ---------------------------------------------------------------------------
# 快照 ~/.1t-code 以验证未污染
# ---------------------------------------------------------------------------
function Get-UserDataSnapshot {
  $dir = Join-Path $HOME '.1t-code'
  if (-not (Test-Path $dir)) { return '<不存在>' }
  $items = Get-ChildItem -Path $dir -Recurse -Force -ErrorAction SilentlyContinue |
    Sort-Object FullName |
    ForEach-Object {
      if ($_.PSIsContainer) { "D|$($_.FullName)|$($_.LastWriteTimeUtc.Ticks)" }
      else { "F|$($_.FullName)|$($_.Length)|$($_.LastWriteTimeUtc.Ticks)" }
    }
  return ($items -join "`n")
}

# ---------------------------------------------------------------------------
# 场景定义
# ---------------------------------------------------------------------------
function Test-SceneSelected {
  param([string]$Name)
  if ($Scenes -eq 'all') { return $true }
  return (($Scenes -split ',') | ForEach-Object { $_.Trim() }) -contains $Name
}

function New-SceneDir {
  param([string]$Name, [string]$Theme = 'light')
  $sceneHome = Join-Path $script:SandboxRoot ("home_$Name")
  $work = Join-Path $script:SandboxRoot ("work_$Name")
  if (Test-Path $sceneHome) { Remove-Item $sceneHome -Recurse -Force }
  if (Test-Path $work) { Remove-Item $work -Recurse -Force }
  New-Item -ItemType Directory -Path $sceneHome, $work -Force | Out-Null
  if ($Theme) { Write-SettingsJson -HomeDir $sceneHome -Theme $Theme }
  return [pscustomobject]@{ Home = $sceneHome; Work = $work }
}

# 侧栏底部各控件的逻辑坐标（v3：待办/用量/设置 行 → 三态主题图标行 → 连接状态）。
function Get-SidebarGeometry {
  param([IntPtr]$Handle)
  $size = Get-ClientLogicalSize -Handle $Handle
  return [pscustomobject]@{
    Width = $size.Width
    Height = $size.Height
    SettingsX = 78.0
    SettingsY = $size.Height - 93.0
    ThemeDarkX = 76.0
    ThemeLightX = 52.0
    ThemeY = $size.Height - 57.0
    ComposerX = [Math]::Min(500.0, $size.Width * 0.42)
    ComposerY = $size.Height - 112.0
    BackX = 31.0
    BackY = 27.0
  }
}

# 场景 1：首次启动引导页（空 ONE_T_HOME，剥离 API Key 环境变量）
function Scene-Onboarding {
  if (-not (Test-SceneSelected 'onboarding')) { return }
  $sceneHome = Join-Path $script:SandboxRoot 'home_onboarding'
  $work = Join-Path $script:SandboxRoot 'work_onboarding'
  New-Item -ItemType Directory -Path $sceneHome, $work -Force | Out-Null
  $ok = $false; $reachable = $false; $note = ''
  try {
    $win = Start-OneTApp -OneTHome $sceneHome -WorkDir $work -StripApiKeys
    $null = Invoke-Screenshot -Handle $win.Handle -File '01-onboarding.png'
    $reachable = $true; $ok = $true; $note = '空 ONE_T_HOME 且剥离 API Key 环境变量后直接进入引导页'
  } catch {
    $note = "异常：$($_.Exception.Message)"
    Write-Log $note 'ERROR'
  } finally {
    Stop-OneTApp
    Record-Scene -Name 'onboarding' -File '01-onboarding.png' -Reachable $reachable -Success $ok -Note $note
  }
}

# 场景 2/3：浅色主题对话空态 → 真实输入中文消息并回车 → mock 回复后
function Scene-ChatLight {
  $needEmpty = Test-SceneSelected 'chat-empty-light'
  $needReply = Test-SceneSelected 'chat-reply-light'
  if (-not ($needEmpty -or $needReply)) { return }
  $dirs = New-SceneDir -Name 'light' -Theme 'light'
  $okEmpty = $false; $okReply = $false; $reachEmpty = $false; $reachReply = $false; $note = ''
  try {
    $win = Start-OneTApp -OneTHome $dirs.Home -WorkDir $dirs.Work
    $geo = Get-SidebarGeometry -Handle $win.Handle
    if ($needEmpty) {
      $null = Invoke-Screenshot -Handle $win.Handle -File '02-chat-empty-light.png'
      $reachEmpty = $true; $okEmpty = $true
    }
    if ($needReply) {
      # 点击输入框使其获得焦点
      Click-ClientLogical -Handle $win.Handle -LogicalX $geo.ComposerX -LogicalY $geo.ComposerY
      Start-Sleep -Milliseconds 300
      Send-TypeText -Text '你好，介绍一下你自己'
      Start-Sleep -Milliseconds 500
      $null = Invoke-Screenshot -Handle $win.Handle -File '03-chat-draft.png'
      Assert-AppForeground -Handle $win.Handle -Phase '提交前'
      Send-KeyTap ([byte]$VK.RETURN)
      Start-Sleep -Milliseconds 3500  # EchoMockProvider 无延时即时流式，留足渲染时间
      $null = Invoke-Screenshot -Handle $win.Handle -File '03b-chat-reply-light.png'
      $reachReply = $true; $okReply = $true
      $note = 'SendInput Unicode 逐字符键入中文 + Enter 提交，等待 3.5s 截图；截图前校验前台窗口为 1t-code'
    }
  } catch {
    $note = "异常：$($_.Exception.Message)"
    Write-Log $note 'ERROR'
  } finally {
    Stop-OneTApp
    if ($needEmpty) { Record-Scene -Name 'chat-empty-light' -File '02-chat-empty-light.png' -Reachable $reachEmpty -Success $okEmpty -Note 'mock provider/light 主题 settings.json，跳过引导进入主界面' }
    if ($needReply) { Record-Scene -Name 'chat-reply-light' -File '03b-chat-reply-light.png' -Reachable $reachReply -Success $okReply -Note $note }
  }
}

# WinForms SendKeys 发送组合键（Ctrl+, 等按键经 SendInput 虚拟键路径无法被 Flutter 识别时使用）。
function Send-SendKeys {
  param([string]$Keys, [int]$WaitMs = 120)
  [System.Windows.Forms.SendKeys]::SendWait($Keys)
  Start-Sleep -Milliseconds $WaitMs
}

# 场景 4：浅色设置页
function Scene-SettingsLight {
  if (-not (Test-SceneSelected 'settings')) { return }
  $reach = $false; $ok = $false; $note = ''
  try {
    $dirs = New-SceneDir -Name 'settings' -Theme 'light'
    $win = Start-OneTApp -OneTHome $dirs.Home -WorkDir $dirs.Work
    $geo = Get-SidebarGeometry -Handle $win.Handle
    Click-ClientLogical -Handle $win.Handle -LogicalX $geo.SettingsX -LogicalY $geo.SettingsY
    Start-Sleep -Milliseconds 1000
    $null = Invoke-Screenshot -Handle $win.Handle -File '04-settings.png'
    $reach = $true; $ok = $true
    $note = '点击侧栏「设置」行进入设置页（浅色）'
  } catch {
    $note = "异常：$($_.Exception.Message)"; Write-Log $note 'ERROR'
  } finally {
    Stop-OneTApp
    Record-Scene -Name 'settings' -File '04-settings.png' -Reachable $reach -Success $ok -Note $note
  }
}

# 场景 5：全局命令面板（Ctrl+K，过滤词 model）
function Scene-Palette {
  if (-not (Test-SceneSelected 'palette')) { return }
  $reach = $false; $ok = $false; $note = ''
  try {
    $dirs = New-SceneDir -Name 'palette' -Theme 'light'
    $win = Start-OneTApp -OneTHome $dirs.Home -WorkDir $dirs.Work
    $geo = Get-SidebarGeometry -Handle $win.Handle
    Click-ClientLogical -Handle $win.Handle -LogicalX $geo.ComposerX -LogicalY $geo.ComposerY
    Assert-AppForeground -Handle $win.Handle -Phase 'Ctrl+K 前'
    Send-Ctrl ([byte]$VK.K)
    Start-Sleep -Milliseconds 1200
    $null = Invoke-Screenshot -Handle $win.Handle -File '05-palette.png'
    # 输入过滤词，验证真实键盘输入进命令面板
    Assert-AppForeground -Handle $win.Handle -Phase '过滤词输入前'
    Send-TypeText -Text 'model'
    Start-Sleep -Milliseconds 900
    $null = Invoke-Screenshot -Handle $win.Handle -File '05-command-palette.png'
    Assert-AppForeground -Handle $win.Handle -Phase 'Esc 前'
    Send-KeyTap ([byte]$VK.ESCAPE)
    Start-Sleep -Milliseconds 400
    $reach = $true; $ok = $true
    $note = '点击输入框聚焦后 SendInput Ctrl+K 打开命令面板（05-palette），键入过滤词 model（05-command-palette），Esc 关闭'
  } catch {
    $note = "异常：$($_.Exception.Message)"; Write-Log $note 'ERROR'
  } finally {
    Stop-OneTApp
    Record-Scene -Name 'palette' -File '05-command-palette.png' -Reachable $reach -Success $ok -Note $note
  }
}

# 场景 6/7/8：点击侧栏底部三态主题控件「深色」→ 校验 settings.json == dark 且亮度下降
# → 06-chat-dark → 08-chat-reply-dark → 07-settings-dark
function Scene-DarkTheme {
  $needDark = Test-SceneSelected 'chat-dark'
  $needSettingsDark = Test-SceneSelected 'settings-dark'
  $needReplyDark = Test-SceneSelected 'chat-reply-dark'
  if (-not ($needDark -or $needSettingsDark -or $needReplyDark)) { return }
  $reach = $false; $ok = $false; $note = ''
  try {
    $dirs = New-SceneDir -Name 'dark' -Theme 'light'
    $win = Start-OneTApp -OneTHome $dirs.Home -WorkDir $dirs.Work
    $geo = Get-SidebarGeometry -Handle $win.Handle
    Write-Log ("侧栏几何：设置=({0},{1}) 主题深色=({2},{3}) 输入框=({4},{5}) 客户逻辑 {6}x{7}" -f $geo.SettingsX, $geo.SettingsY, $geo.ThemeDarkX, $geo.ThemeY, $geo.ComposerX, $geo.ComposerY, $geo.Width, $geo.Height)
    $null = Invoke-Screenshot -Handle $win.Handle -File '06a-before-theme-toggle.png'
    $lightLum = Get-ImageAverageLuminance -Path (Join-Path $OutDir '06a-before-theme-toggle.png')
    # 点击三态主题控件中的「深色」选项
    Click-ClientLogical -Handle $win.Handle -LogicalX $geo.ThemeDarkX -LogicalY $geo.ThemeY
    Start-Sleep -Milliseconds 600
    $savedOk = Wait-SavedTheme -HomeDir $dirs.Home -Expected 'dark' -TimeoutMs 5000
    $saved = Get-SavedTheme -HomeDir $dirs.Home
    Write-Log ("主题切换后沙箱 settings.json theme='{0}'，断言 dark={1}" -f $saved, $savedOk)
    if (-not $savedOk) { throw "点击深色主题后 settings.json 未写入 theme=dark（当前 '$saved'）" }
    Start-Sleep -Milliseconds 800
    $darkInfo = Invoke-Screenshot -Handle $win.Handle -File '06-chat-dark.png'
    $darkLum = Get-ImageAverageLuminance -Path (Join-Path $OutDir '06-chat-dark.png')
    Write-Log ("平均亮度：切换前 light={0:N1}，切换后 dark={1:N1}" -f $lightLum, $darkLum)
    if ($darkLum -ge ($lightLum * 0.6)) {
      throw "深色截图亮度未明显下降（light=$([Math]::Round($lightLum,1)) dark=$([Math]::Round($darkLum,1))）"
    }

    if ($needReplyDark) {
      Click-ClientLogical -Handle $win.Handle -LogicalX $geo.ComposerX -LogicalY $geo.ComposerY
      Start-Sleep -Milliseconds 300
      Send-TypeText -Text '深色主题下再问一次'
      Start-Sleep -Milliseconds 300
      Assert-AppForeground -Handle $win.Handle -Phase '深色提交前'
      Send-KeyTap ([byte]$VK.RETURN)
      Start-Sleep -Milliseconds 3500
      $null = Invoke-Screenshot -Handle $win.Handle -File '08-chat-reply-dark.png'
    }

    if ($needSettingsDark) {
      Click-ClientLogical -Handle $win.Handle -LogicalX $geo.SettingsX -LogicalY $geo.SettingsY
      Start-Sleep -Milliseconds 1000
      $null = Invoke-Screenshot -Handle $win.Handle -File '07-settings-dark.png'
    }

    $reach = $true; $ok = $true
    $note = ("点击侧栏底部三态主题控件「深色」({0},{1})；settings.json theme={2}；平均亮度 {3:N1}→{4:N1}" -f $geo.ThemeDarkX, $geo.ThemeY, $saved, $lightLum, $darkLum)
  } catch {
    $note = "异常：$($_.Exception.Message)"; Write-Log $note 'ERROR'
  } finally {
    Stop-OneTApp
    if ($needDark) { Record-Scene -Name 'chat-dark' -File '06-chat-dark.png' -Reachable $reach -Success $ok -Note $note }
    if ($needSettingsDark) { Record-Scene -Name 'settings-dark' -File '07-settings-dark.png' -Reachable $reach -Success $ok -Note '切换深色后点击侧栏「设置」' }
    if ($needReplyDark) { Record-Scene -Name 'chat-reply-dark' -File '08-chat-reply-dark.png' -Reachable $reach -Success $ok -Note '深色主题下发送消息，等待 mock 回复截图' }
  }
}

# ---------------------------------------------------------------------------
# 主流程
# ---------------------------------------------------------------------------
Write-Log "========== 开始真实桌面截图（$($Scenes)）=========="
Write-Log "构建产物：$ExePath"
Write-Log "输出目录：$OutDir"
if (-not (Test-Path $ExePath)) { Write-Log "缺少可执行文件，请先在 gui/ 执行 flutter build windows --release" 'ERROR'; exit 1 }

$script:SavedOneTHome = [Environment]::GetEnvironmentVariable('ONE_T_HOME', 'Process')
$beforeSnapshot = Get-UserDataSnapshot
Initialize-Sandbox

try {
  Scene-Onboarding
  Scene-ChatLight
  Scene-SettingsLight
  Scene-Palette
  Scene-DarkTheme
} finally {
  Stop-OneTApp
  Restore-ChildEnv
}

$afterSnapshot = Get-UserDataSnapshot
$polluted = ($beforeSnapshot -ne $afterSnapshot)
Write-Log ("~/.1t-code 运行前后一致：{0}" -f (-not $polluted))
if ($polluted) {
  $beforeLines = $beforeSnapshot -split "`n"
  $afterLines = $afterSnapshot -split "`n"
  $diff = Compare-Object $beforeLines $afterLines
  if ($diff) { Write-Log ("差异：" + ($diff | Out-String)) 'WARN' }
}

Write-Log "场景汇总："
$failed = 0
foreach ($e in $SceneLog) {
  if (-not $e.Success) { $failed++ }
  Write-Log ("  - {0} | {1} | 可达={2} 成功={3} | {4}" -f $e.Scene, $e.File, $e.Reachable, $e.Success, $e.Note)
}
Write-Log "========== 完成（失败场景数 $failed）=========="
if ($failed -gt 0) { exit 1 }
