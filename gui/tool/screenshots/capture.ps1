#requires -Version 5.1
<#
.SYNOPSIS
  真实桌面自动化截图脚本（1t-code GUI 改版前基线）。

.DESCRIPTION
  启动已构建的 Windows release 可执行文件 one_t_code_gui.exe，使用隔离的
  ONE_T_HOME 与临时工作目录，通过 Win32 API 将窗口前置、裁剪窗口区域截图，
  并用真实键盘/鼠标输入（剪贴板粘贴 + 虚拟键、鼠标点击）驱动应用，
  逐个场景输出 PNG 到 gui/docs/screenshots/before/real/，同时记录每个场景的
  可达性/成功与否与运行前后 ~/.1t-code 的对比结果。

  本脚本只做启动、输入与截图，不修改任何 Dart 源码，也不写入真实 ~/.1t-code。

.PARAMETER Scenes
  要执行的场景名（逗号分隔），或 all（默认全部）。

.PARAMETER OutDir
  截图输出目录，默认 gui/docs/screenshots/before/real。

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
  $OutDir = Join-Path $GuiDir 'docs\screenshots\before\real'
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
  if ([ShotWin32]::GetForegroundWindow() -eq $Handle) {
    Write-Log "窗口已前置：$Handle"
    return $true
  }
  Write-Log ("窗口未能成为前台（foreground={0}）" -f [ShotWin32]::GetForegroundWindow()) 'WARN'
  return $false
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
  try {
    $gfx.CopyFromScreen($left, $top, 0, 0, (New-Object System.Drawing.Size $w, $h))
    $bmp.Save($Path, [System.Drawing.Imaging.ImageFormat]::Png)
  } finally {
    $gfx.Dispose()
    $bmp.Dispose()
  }
  return [pscustomobject]@{ Path = $Path; Left = $left; Top = $top; Width = $w; Height = $h }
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
  $dpi = 96.0
  try {
    $d = [ShotWin32]::GetDpiForWindow($Handle)
    if ($d -gt 0) { $dpi = [double]$d }
  } catch { }
  $scale = $dpi / 96.0
  $x = [int]($origin.Left + $LogicalX * $scale)
  $y = [int]($origin.Top + $LogicalY * $scale)
  Write-Log ("点击客户端逻辑坐标 ({0},{1}) → 物理 ({2},{3})，DPI={4} 缩放={5}，客户端 {6}x{7} @({8},{9})" -f $LogicalX, $LogicalY, $x, $y, $dpi, $scale, $origin.Width, $origin.Height, $origin.Left, $origin.Top)
  [void](Set-WindowForeground -Handle $Handle)
  Invoke-Click -X $x -Y $y
}

function Record-Scene {
  param([string]$Name, [string]$File, [bool]$Reachable, [bool]$Success, [string]$Note)
  $path = if ($File) { Join-Path $OutDir $File } else { '' }
  $entry = [pscustomobject]@{ Scene = $Name; File = $File; Reachable = $Reachable; Success = $Success; Note = $Note }
  $null = $SceneLog.Add($entry)
  Write-Log ("场景 {0}：文件={1} 可达={2} 成功={3} 备注={4}" -f $Name, $File, $Reachable, $Success, $Note)
}

function Invoke-Screenshot {
  param([IntPtr]$Handle, [string]$File)
  $path = Join-Path $OutDir $File
  if (Test-Path $path) { Remove-Item $path -Force }
  $info = Save-WindowScreenshot -Handle $Handle -Path $path
  Write-Log ("截图 {0}：{1}x{2} @({3},{4})，{5} 字节" -f $File, $info.Width, $info.Height, $info.Left, $info.Top, (Get-Item $path).Length)
  return $info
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
  $sceneHome = Join-Path $script:SandboxRoot 'home_light'
  $work = Join-Path $script:SandboxRoot 'work_light'
  New-Item -ItemType Directory -Path $sceneHome, $work -Force | Out-Null
  Write-SettingsJson -HomeDir $sceneHome -Theme 'light'
  $okEmpty = $false; $okReply = $false; $reachEmpty = $false; $reachReply = $false; $note = ''
  try {
    $win = Start-OneTApp -OneTHome $sceneHome -WorkDir $work
    if ($needEmpty) {
      $null = Invoke-Screenshot -Handle $win.Handle -File '02-chat-empty-light.png'
      $reachEmpty = $true; $okEmpty = $true
    }
    if ($needReply) {
      # 点击输入框使其获得焦点
      Click-ClientLogical -Handle $win.Handle -LogicalX 555 -LogicalY 725
      Start-Sleep -Milliseconds 300
      Send-TypeText -Text '你好，介绍一下你自己'
      Start-Sleep -Milliseconds 400
      $null = Invoke-Screenshot -Handle $win.Handle -File '03a-chat-draft-light.png'
      Send-KeyTap ([byte]$VK.RETURN)
      Start-Sleep -Milliseconds 3500  # EchoMockProvider 无延时即时流式，留足渲染时间
      $null = Invoke-Screenshot -Handle $win.Handle -File '03-chat-reply-light.png'
      $reachReply = $true; $okReply = $true
      $note = 'SendInput Unicode 逐字符键入中文 + Enter 提交，等待 3.5s 截图'
    }
  } catch {
    $note = "异常：$($_.Exception.Message)"
    Write-Log $note 'ERROR'
  } finally {
    Stop-OneTApp
    if ($needEmpty) { Record-Scene -Name 'chat-empty-light' -File '02-chat-empty-light.png' -Reachable $reachEmpty -Success $okEmpty -Note 'mock provider/light 主题 settings.json，跳过引导进入主界面' }
    if ($needReply) { Record-Scene -Name 'chat-reply-light' -File '03-chat-reply-light.png' -Reachable $reachReply -Success $okReply -Note $note }
  }
}

# WinForms SendKeys 发送组合键（Ctrl+, 等按键经 SendInput 虚拟键路径无法被 Flutter 识别时使用）。
function Send-SendKeys {
  param([string]$Keys, [int]$WaitMs = 120)
  [System.Windows.Forms.SendKeys]::SendWait($Keys)
  Start-Sleep -Milliseconds $WaitMs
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

# 场景 4/5/6：设置页（Ctrl+, 与侧栏「设置」点击）、命令面板（Ctrl+K）、主题切换（点击侧栏主题按钮）
function Scene-SettingsPaletteTheme {
  $needSettings = Test-SceneSelected 'settings'
  $needPalette = Test-SceneSelected 'palette'
  $needDark = Test-SceneSelected 'chat-dark'
  if (-not ($needSettings -or $needPalette -or $needDark)) { return }

  if ($needSettings) {
    $reach = $false; $ok = $false; $note = ''
    try {
      $dirs = New-SceneDir -Name 'settings'
      $win = Start-OneTApp -OneTHome $dirs.Home -WorkDir $dirs.Work
      # 探针：应用启动后无聚焦节点，先 SendKeys Ctrl+, 观察是否进入设置页（随后截图留证）
      Send-SendKeys '^,' 400
      Start-Sleep -Milliseconds 900
      $null = Invoke-Screenshot -Handle $win.Handle -File '04a-ctrl-comma-probe.png'
      # 主路径：点击侧栏「设置」行
      Click-ClientLogical -Handle $win.Handle -LogicalX 65 -LogicalY 719
      Start-Sleep -Milliseconds 1000
      $null = Invoke-Screenshot -Handle $win.Handle -File '04-settings.png'
      # 点击左上角返回箭头回到对话
      Click-ClientLogical -Handle $win.Handle -LogicalX 40 -LogicalY 32
      Start-Sleep -Milliseconds 900
      $null = Invoke-Screenshot -Handle $win.Handle -File '04b-back-to-chat.png'
      $reach = $true; $ok = $true
      $note = 'Ctrl+, 探针截图 04a-ctrl-comma-probe；主路径点击侧栏「设置」进入 04-settings；返回箭头 04b'
    } catch {
      $note = "异常：$($_.Exception.Message)"; Write-Log $note 'ERROR'
    } finally {
      Stop-OneTApp
      Record-Scene -Name 'settings' -File '04-settings.png' -Reachable $reach -Success $ok -Note $note
    }
  }

  if ($needPalette) {
    $reach = $false; $ok = $false; $note = ''
    try {
      $dirs = New-SceneDir -Name 'palette'
      $win = Start-OneTApp -OneTHome $dirs.Home -WorkDir $dirs.Work
      Click-ClientLogical -Handle $win.Handle -LogicalX 555 -LogicalY 725
      Send-Ctrl ([byte]$VK.K)
      Start-Sleep -Milliseconds 1200
      $null = Invoke-Screenshot -Handle $win.Handle -File '05-palette.png'
      # 输入过滤词，验证真实键盘输入进命令面板
      Send-TypeText -Text 'model'
      Start-Sleep -Milliseconds 800
      $null = Invoke-Screenshot -Handle $win.Handle -File '05b-palette-filter.png'
      Send-KeyTap ([byte]$VK.ESCAPE)
      Start-Sleep -Milliseconds 400
      $reach = $true; $ok = $true
      $note = '点击输入框聚焦后 SendInput Ctrl+K 打开命令面板，键入过滤词 model，Esc 关闭'
    } catch {
      $note = "异常：$($_.Exception.Message)"; Write-Log $note 'ERROR'
    } finally {
      Stop-OneTApp
      Record-Scene -Name 'palette' -File '05-palette.png' -Reachable $reach -Success $ok -Note $note
    }
  }

  if ($needDark) {
    $reach = $false; $ok = $false; $note = ''
    try {
      $dirs = New-SceneDir -Name 'dark' -Theme 'light'
      $win = Start-OneTApp -OneTHome $dirs.Home -WorkDir $dirs.Work
      $null = Invoke-Screenshot -Handle $win.Handle -File '06a-before-theme-toggle.png'
      # 侧栏底部主题切换按钮（点击后 light → dark）
      Click-ClientLogical -Handle $win.Handle -LogicalX 70 -LogicalY 756
      Start-Sleep -Milliseconds 1200
      $null = Invoke-Screenshot -Handle $win.Handle -File '06-chat-dark.png'
      $saved = Get-Content (Join-Path $dirs.Home 'settings.json') -Raw -ErrorAction SilentlyContinue
      Write-Log "主题切换后沙箱 settings.json：$saved"
      $reach = $true; $ok = $true; $note = '点击侧栏底部主题按钮 light→dark'
    } catch {
      $note = "异常：$($_.Exception.Message)"; Write-Log $note 'ERROR'
    } finally {
      Stop-OneTApp
      Record-Scene -Name 'chat-dark' -File '06-chat-dark.png' -Reachable $reach -Success $ok -Note $note
    }
  }
}

# ---------------------------------------------------------------------------
# 主流程
# ---------------------------------------------------------------------------
Write-Log "========== 开始真实桌面截图（$($Scenes)） =========="
Write-Log "构建产物：$ExePath"
if (-not (Test-Path $ExePath)) { Write-Log "缺少可执行文件，请先在 gui/ 执行 flutter build windows --release" 'ERROR'; exit 1 }

$script:SavedOneTHome = [Environment]::GetEnvironmentVariable('ONE_T_HOME', 'Process')
$beforeSnapshot = Get-UserDataSnapshot
Initialize-Sandbox

try {
  Scene-Onboarding
  Scene-ChatLight
  Scene-SettingsPaletteTheme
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
foreach ($e in $SceneLog) {
  Write-Log ("  - {0} | {1} | 可达={2} 成功={3} | {4}" -f $e.Scene, $e.File, $e.Reachable, $e.Success, $e.Note)
}
Write-Log "========== 完成 =========="
