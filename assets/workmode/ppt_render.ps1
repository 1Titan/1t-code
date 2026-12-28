# Render slides of a PPTX to PNG with PowerPoint COM (Windows PowerShell 5.1 / PowerShell 7).
# Usage:
#   ppt_render.ps1 -Path deck.pptx -OutDir outdir [-Slides "1,3-4"] [-Width 1280] [-Height 720]
# Writes a single JSON object to stdout:
#   {"ok":true,"width":1280,"height":720,"slides":[{"slide":1,"path":"...","width":1280,"height":720}]}
# Errors go to stderr. Exit codes: 0 ok, 2 PowerPoint not installed/unavailable, 3 COM/input error, 4 file not found.
param(
  [Parameter(Mandatory = $true)][string]$Path,
  [Parameter(Mandatory = $true)][string]$OutDir,
  [string]$Slides = '',
  [int]$Width = 1280,
  [int]$Height = 720
)

$ErrorActionPreference = 'Stop'
try {
  [Console]::OutputEncoding = New-Object System.Text.UTF8Encoding($false)
  $OutputEncoding = New-Object System.Text.UTF8Encoding($false)
} catch {}

$MsoTrue = -1
$MsoFalse = 0

$result = $null
$exitCode = 0
$errMsg = $null
$notInstalled = $false
$fullPath = [System.IO.Path]::GetFullPath($Path)
$outDirFull = [System.IO.Path]::GetFullPath($OutDir)

if (-not (Test-Path -LiteralPath $fullPath)) {
  [Console]::Error.WriteLine("file not found: $fullPath")
  exit 4
}
if ($Width -lt 64 -or $Width -gt 8192 -or $Height -lt 64 -or $Height -gt 8192) {
  [Console]::Error.WriteLine("invalid size: ${Width}x${Height}")
  exit 3
}

$before = @(Get-Process -Name POWERPNT -ErrorAction SilentlyContinue | ForEach-Object { $_.Id })
$weStarted = ($before.Count -eq 0)
$app = $null
$pres = $null

try {
  try {
    $app = New-Object -ComObject PowerPoint.Application
  } catch {
    $notInstalled = $true
    throw ("PowerPoint is not installed or not available: " + $_.Exception.Message)
  }
  # PowerPoint refuses Visible = msoFalse; keep it visible (minimized when we started it).
  try { $app.Visible = $MsoTrue } catch {}
  try {
    $pres = $app.Presentations.Open($fullPath, $MsoTrue, $MsoFalse, $MsoFalse)
  } catch {
    $pres = $app.Presentations.Open($fullPath, $MsoTrue, $MsoFalse, $MsoTrue)
  }
  if ($weStarted) {
    try { $app.WindowState = 2 } catch {}
  }

  $count = $pres.Slides.Count
  if ($count -lt 1) { throw "presentation has no slides: $fullPath" }

  $requested = @()
  if ($Slides -and $Slides.Trim().Length -gt 0) {
    foreach ($part in $Slides.Split(',')) {
      $p = $part.Trim()
      if (-not $p) { continue }
      if ($p -match '^(\d+)-(\d+)$') {
        $a = [int]$Matches[1]; $b = [int]$Matches[2]
        if ($a -gt $b) { $tmp = $a; $a = $b; $b = $tmp }
        foreach ($n in ($a..$b)) { $requested += $n }
      } elseif ($p -match '^\d+$') {
        $requested += [int]$p
      } else {
        throw "invalid slide selection: $p"
      }
    }
  } else {
    $requested = @(1..$count)
  }

  $seen = @{}
  $targets = @()
  foreach ($n in $requested) {
    if ($n -lt 1 -or $n -gt $count) { throw "slide $n out of range (1..$count)" }
    if (-not $seen.ContainsKey($n)) { $seen[$n] = $true; $targets += $n }
  }
  if ($targets.Count -eq 0) { throw 'no slides selected' }

  if (-not (Test-Path -LiteralPath $outDirFull)) {
    New-Item -ItemType Directory -Force -Path $outDirFull | Out-Null
  }
  $outDirFull = [System.IO.Path]::GetFullPath($outDirFull)

  $list = New-Object System.Collections.ArrayList
  foreach ($i in $targets) {
    $sl = $pres.Slides.Item($i)
    $file = Join-Path $outDirFull ("slide-{0:d2}.png" -f $i)
    if (Test-Path -LiteralPath $file) { Remove-Item -LiteralPath $file -Force }
    $sl.Export($file, 'PNG', $Width, $Height)
    if (-not (Test-Path -LiteralPath $file)) { throw "export did not produce a file: $file" }
    [void]$list.Add([ordered]@{ slide = $i; path = $file; width = $Width; height = $Height })
  }

  $result = [ordered]@{ ok = $true; width = $Width; height = $Height; slides = $list }
} catch {
  if ($exitCode -eq 0) {
    if ($notInstalled) {
      $exitCode = 2
      $errMsg = "PowerPoint is not installed or not available: " + $_.Exception.Message
    } else {
      $exitCode = 3
      $errMsg = "PPT render failed: " + $_.Exception.Message
    }
  }
} finally {
  try { if ($pres) { $pres.Close() } } catch {}
  try { if ($app -and $weStarted) { $app.Quit() } } catch {}
  try { if ($pres) { [void][Runtime.InteropServices.Marshal]::FinalReleaseComObject($pres) } } catch {}
  try { if ($app) { [void][Runtime.InteropServices.Marshal]::FinalReleaseComObject($app) } } catch {}
  $pres = $null; $app = $null
  [GC]::Collect(); [GC]::WaitForPendingFinalizers()
  Start-Sleep -Milliseconds 300
  # Only kill PowerPoint processes that appeared during this call.
  foreach ($proc in @(Get-Process -Name POWERPNT -ErrorAction SilentlyContinue)) {
    if ($before -notcontains $proc.Id) {
      try { $proc.Kill() } catch {}
    }
  }
}

if ($exitCode -ne 0) {
  [Console]::Error.WriteLine($errMsg)
  exit $exitCode
}
[Console]::Out.WriteLine((ConvertTo-Json -InputObject $result -Depth 8 -Compress))
exit 0
