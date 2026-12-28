# Build a new 16:9 PPTX from a JSON outline with PowerPoint COM.
# Usage:
#   ppt_build.ps1 -OutlineFile outline.json -OutPath deck.pptx
# Outline JSON: either an array of slides or an object:
#   {
#     "theme": { "background": "#F7F9FC", "titleColor": "#1E293B", "textColor": "#334155",
#                "accentColor": "#2563EB", "font": "Microsoft YaHei" },
#     "slides": [
#       { "title": "...", "subtitle": "...", "bullets": ["..."], "notes": "...", "layout": "title|section|title_content|blank" }
#     ]
#   }
# Writes a single JSON object to stdout: {"ok":true,"path":"...","slides":2}
# Errors go to stderr. Exit codes: 0 ok, 2 PowerPoint not installed/unavailable, 3 COM/input error, 4 file not found.
param(
  [Parameter(Mandatory = $true)][string]$OutlineFile,
  [Parameter(Mandatory = $true)][string]$OutPath
)

$ErrorActionPreference = 'Stop'
try {
  [Console]::OutputEncoding = New-Object System.Text.UTF8Encoding($false)
  $OutputEncoding = New-Object System.Text.UTF8Encoding($false)
} catch {}

$MsoTrue = -1
$MsoFalse = 0
$PpSaveAsOpenXMLPresentation = 24
$ppLayoutTitle = 1
$ppLayoutTitleOnly = 11
$ppLayoutBlank = 12

function Convert-HexColor([string]$hex) {
  if ([string]::IsNullOrWhiteSpace($hex)) { return $null }
  $h = $hex.Trim().TrimStart('#')
  if ($h.Length -eq 3) { $h = '' + $h[0] + $h[0] + $h[1] + $h[1] + $h[2] + $h[2] }
  if ($h -notmatch '^[0-9a-fA-F]{6}$') { return $null }
  $r = [Convert]::ToInt32($h.Substring(0, 2), 16)
  $g = [Convert]::ToInt32($h.Substring(2, 2), 16)
  $b = [Convert]::ToInt32($h.Substring(4, 2), 16)
  return [int]($r + $g * 256 + $b * 65536)
}

function Set-SlideBackground($sl, $rgb) {
  if ($null -eq $rgb) { return }
  try {
    $sl.FollowMasterBackground = $MsoFalse
    $sl.Background.Fill.Solid()
    $sl.Background.Fill.ForeColor.RGB = $rgb
  } catch {}
}

function Set-TextStyle($shape, [string]$fontName, $colorRgb, [double]$size) {
  try {
    $tr = $shape.TextFrame.TextRange
    if ($fontName) {
      $tr.Font.Name = $fontName
      try { $tr.Font.NameFarEast = $fontName } catch {}
    }
    if ($size -gt 0) { $tr.Font.Size = $size }
    if ($null -ne $colorRgb) { $tr.Font.Color.RGB = $colorRgb }
  } catch {}
}

function Set-SlideNotes($sl, [string]$notes) {
  if ([string]::IsNullOrEmpty($notes)) { return }
  try {
    $np = $sl.NotesPage
    for ($k = 1; $k -le $np.Shapes.Count; $k++) {
      $sh = $np.Shapes.Item($k)
      try {
        if ($sh.HasTextFrame -and $sh.PlaceholderFormat.Type -eq 2) {
          $sh.TextFrame.TextRange.Text = $notes
          return
        }
      } catch {}
    }
  } catch {}
}

function Get-SecondTextBox($sl, $titleShapeName) {
  for ($j = 1; $j -le $sl.Shapes.Count; $j++) {
    $sh = $sl.Shapes.Item($j)
    if ($titleShapeName -and $sh.Name -eq $titleShapeName) { continue }
    try { if ($sh.HasTextFrame) { return $sh } } catch {}
  }
  return $null
}

$result = $null
$exitCode = 0
$errMsg = $null
$notInstalled = $false
$outFull = [System.IO.Path]::GetFullPath($OutPath)
$outlineFull = [System.IO.Path]::GetFullPath($OutlineFile)

if (-not (Test-Path -LiteralPath $outlineFull)) {
  [Console]::Error.WriteLine("outline file not found: $outlineFull")
  exit 4
}

$before = @(Get-Process -Name POWERPNT -ErrorAction SilentlyContinue | ForEach-Object { $_.Id })
$weStarted = ($before.Count -eq 0)
$app = $null
$pres = $null

try {
  $rawText = [System.IO.File]::ReadAllText($outlineFull, [System.Text.Encoding]::UTF8)
  if ([string]::IsNullOrWhiteSpace($rawText)) { throw 'outline JSON is empty' }
  $raw = ConvertFrom-Json -InputObject $rawText

  $theme = $null
  $slideItems = @()
  if ($raw -is [System.Array]) {
    $slideItems = @($raw)
  } elseif ($null -ne $raw -and $raw.PSObject.Properties['slides']) {
    $slideItems = @($raw.slides)
    if ($raw.PSObject.Properties['theme']) { $theme = $raw.theme }
  } elseif ($null -ne $raw) {
    $slideItems = @($raw)
  }
  if ($slideItems.Count -lt 1) { throw 'outline has no slides' }

  $bgHex = $null; $titleHex = $null; $textHex = $null; $fontName = $null
  if ($theme) {
    if ($theme.PSObject.Properties['background']) { $bgHex = [string]$theme.background }
    if ($theme.PSObject.Properties['titleColor']) { $titleHex = [string]$theme.titleColor }
    if ($theme.PSObject.Properties['textColor']) { $textHex = [string]$theme.textColor }
    if ($theme.PSObject.Properties['font']) { $fontName = [string]$theme.font }
  }
  $bgRgb = Convert-HexColor $bgHex
  $titleRgb = Convert-HexColor $titleHex
  $textRgb = Convert-HexColor $textHex

  try {
    $app = New-Object -ComObject PowerPoint.Application
  } catch {
    $notInstalled = $true
    throw ("PowerPoint is not installed or not available: " + $_.Exception.Message)
  }
  try { $app.Visible = $MsoTrue } catch {}
  if ($weStarted) {
    try { $app.WindowState = 2 } catch {}
  }

  $pres = $app.Presentations.Add($MsoFalse)
  $pres.PageSetup.SlideWidth = 960
  $pres.PageSetup.SlideHeight = 540

  $idx = 0
  foreach ($s in $slideItems) {
    $idx++
    if ($null -eq $s) { throw "slide $idx is empty" }
    $title = if ($s.PSObject.Properties['title'] -and $null -ne $s.title) { [string]$s.title } else { '' }
    $subtitle = if ($s.PSObject.Properties['subtitle'] -and $null -ne $s.subtitle) { [string]$s.subtitle } else { '' }
    $notes = if ($s.PSObject.Properties['notes'] -and $null -ne $s.notes) { [string]$s.notes } else { '' }
    $bullets = @()
    if ($s.PSObject.Properties['bullets'] -and $null -ne $s.bullets) {
      foreach ($b in @($s.bullets)) { if ($null -ne $b -and ([string]$b).Trim().Length -gt 0) { $bullets += [string]$b } }
    }
    $layout = 'title_content'
    if ($idx -eq 1) { $layout = 'title' }
    if ($s.PSObject.Properties['layout'] -and $s.layout) { $layout = [string]$s.layout }

    if ($layout -eq 'blank') {
      $sl = $pres.Slides.Add($idx, $ppLayoutBlank)
    } elseif ($layout -eq 'title' -or $layout -eq 'section') {
      $sl = $pres.Slides.Add($idx, $ppLayoutTitle)
      $titleShapeName = $null
      if ($sl.Shapes.HasTitle) {
        $ts = $sl.Shapes.Title
        $titleShapeName = $ts.Name
        $ts.TextFrame.TextRange.Text = $title
        if ($layout -eq 'section') {
          Set-TextStyle $ts $fontName $titleRgb 40
        } else {
          Set-TextStyle $ts $fontName $titleRgb 40
        }
      }
      if ($subtitle) {
        $ss = Get-SecondTextBox $sl $titleShapeName
        if ($ss) {
          $ss.TextFrame.TextRange.Text = $subtitle
          Set-TextStyle $ss $fontName $textRgb 20
        }
      }
    } else {
      $sl = $pres.Slides.Add($idx, $ppLayoutTitleOnly)
      if ($sl.Shapes.HasTitle) {
        $ts = $sl.Shapes.Title
        $ts.TextFrame.TextRange.Text = $title
        Set-TextStyle $ts $fontName $titleRgb 30
      }
      if ($bullets.Count -gt 0) {
        $tb = $sl.Shapes.AddTextbox(1, 56, 130, 848, 350)
        $tb.Name = 'Body'
        try { $tb.TextFrame.WordWrap = $MsoTrue } catch {}
        try { $tb.TextFrame.AutoSize = 0 } catch {}
        $tb.TextFrame.TextRange.Text = ($bullets -join "`r")
        Set-TextStyle $tb $fontName $textRgb 20
        try {
          $tr = $tb.TextFrame.TextRange
          $tr.ParagraphFormat.Bullet.Visible = $MsoTrue
          $tr.ParagraphFormat.Bullet.Type = 1
          $tr.ParagraphFormat.SpaceAfter = 10
        } catch {}
      }
    }

    Set-SlideBackground $sl $bgRgb
    Set-SlideNotes $sl $notes
  }

  $parent = [System.IO.Path]::GetDirectoryName($outFull)
  if ($parent -and -not (Test-Path -LiteralPath $parent)) {
    New-Item -ItemType Directory -Force -Path $parent | Out-Null
  }
  if (Test-Path -LiteralPath $outFull) { Remove-Item -LiteralPath $outFull -Force }
  $pres.SaveAs($outFull, $PpSaveAsOpenXMLPresentation)
  $result = [ordered]@{ ok = $true; path = $outFull; slides = $idx }
} catch {
  if ($exitCode -eq 0) {
    if ($notInstalled) {
      $exitCode = 2
      $errMsg = "PowerPoint is not installed or not available: " + $_.Exception.Message
    } else {
      $exitCode = 3
      $errMsg = "PPT build failed: " + $_.Exception.Message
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
