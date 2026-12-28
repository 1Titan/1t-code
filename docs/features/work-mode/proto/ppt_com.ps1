# PPT COM prototype (Windows PowerShell 5.1, Microsoft PowerPoint required).
# Actions:
#   create  -Path x.pptx [-OutlineFile outline.json]   build a deck from a JSON outline
#   outline -Path x.pptx                               read texts per slide (JSON to stdout)
#   export  -Path x.pptx -OutDir dir [-Width 1280 -Height 720] [-Slides 1,2]
#   edit    -Path x.pptx -Slide N [-Title t] [-Body b] modify one slide's title/body, save
# Outline JSON: [{ "title": "...", "bullets": ["...", "..."] }, ...]
# Exit codes: 0 ok, 2 PowerPoint not installed, 3 COM/bad input, 4 file not found.
param(
  [Parameter(Mandatory=$true)][ValidateSet('create','outline','export','edit')][string]$Action,
  [Parameter(Mandatory=$true)][string]$Path,
  [string]$OutDir,
  [string]$OutlineFile,
  [int]$Slide = 0,
  [int[]]$Slides = @(),
  [string]$Title,
  [string]$Body,
  [int]$Width = 1280,
  [int]$Height = 720,
  [int]$Dpi = 96
)
$ErrorActionPreference = 'Stop'
$MsoTrue = -1; $MsoFalse = 0
$PpSaveAsOpenXMLPresentation = 24
# Layout constants (PpSlideLayout)
$ppLayoutTitleOnly = 11
$ppLayoutTitle = 1
$ppLayoutText = 2

function Write-Utf8([string]$text, [string]$file) {
  $enc = New-Object System.Text.UTF8Encoding($false)
  [System.IO.File]::WriteAllText($file, $text, $enc)
}

$Path = [System.IO.Path]::GetFullPath($Path)
if ($Action -ne 'create' -and -not (Test-Path -LiteralPath $Path)) {
  Write-Error "file not found: $Path"; exit 4
}

$before = @(Get-Process POWERPNT -ErrorAction SilentlyContinue | ForEach-Object { $_.Id })
$weStarted = ($before.Count -eq 0)
$app = $null; $pres = $null
try {
  $app = New-Object -ComObject PowerPoint.Application
  # PowerPoint often refuses Visible = msoFalse; try it, fall back to showing.
  try { $app.Visible = $MsoFalse } catch { try { $app.Visible = $MsoTrue } catch {} }
  $withWindow = $MsoFalse
  if ($Action -ne 'create') {
    $readOnly = if ($Action -eq 'edit') { $MsoFalse } else { $MsoTrue }
    try { $pres = $app.Presentations.Open($Path, $readOnly, $MsoFalse, $withWindow) }
    catch { $pres = $app.Presentations.Open($Path, $readOnly, $MsoFalse, $MsoTrue) }
  }

  if ($Action -eq 'create') {
    $json = Get-Content -LiteralPath $OutlineFile -Raw -Encoding UTF8 | ConvertFrom-Json
    $pres = $app.Presentations.Add($MsoFalse)
    $pres.PageSetup.SlideWidth = 960
    $pres.PageSetup.SlideHeight = 540
    $idx = 0
    foreach ($s in @($json)) {
      $idx++
      if ($idx -eq 1) {
        $sl = $pres.Slides.Add(1, $ppLayoutTitle)
        if ($sl.Shapes.Count -ge 1) { $sl.Shapes.Item(1).TextFrame.TextRange.Text = [string]$s.title }
        if ($sl.Shapes.Count -ge 2 -and $s.subtitle) { $sl.Shapes.Item(2).TextFrame.TextRange.Text = [string]$s.subtitle }
      } else {
        $sl = $pres.Slides.Add($idx, $ppLayoutTitleOnly)
        $sl.Shapes.Item(1).TextFrame.TextRange.Text = [string]$s.title
        $tb = $sl.Shapes.AddTextbox(1, 48, 120, 864, 360)
        $tb.TextFrame.WordWrap = -1
        $tb.TextFrame.TextRange.Text = (@($s.bullets) -join "`r")
      }
    }
    $pres.SaveAs($Path, $PpSaveAsOpenXMLPresentation)
  }
  elseif ($Action -eq 'outline') {
    $result = @()
    for ($i = 1; $i -le $pres.Slides.Count; $i++) {
      $sl = $pres.Slides.Item($i)
      $texts = @()
      for ($j = 1; $j -le $sl.Shapes.Count; $j++) {
        $sh = $sl.Shapes.Item($j)
        try {
          if ($sh.HasTextFrame -and $sh.TextFrame.HasText) {
            $t = $sh.TextFrame.TextRange.Text
            if ($t) { $texts += ,([string]$t) }
          }
        } catch {}
      }
      $result += ,([ordered]@{ index = $i; layout = $sl.Layout; texts = $texts })
    }
    $jsonOut = ConvertTo-Json -InputObject $result -Depth 6
    Write-Output $jsonOut
  }
  elseif ($Action -eq 'export') {
    if (-not $OutDir) { Write-Error '-OutDir required'; exit 3 }
    New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
    $OutDir = [System.IO.Path]::GetFullPath($OutDir)
    $targets = @()
    if ($Slides -and $Slides.Count -gt 0) { $targets = $Slides } else { $targets = 1..$pres.Slides.Count }
    foreach ($i in $targets) {
      if ($i -lt 1 -or $i -gt $pres.Slides.Count) { continue }
      $sl = $pres.Slides.Item($i)
      $file = Join-Path $OutDir ("slide-{0:d2}.png" -f $i)
      $sl.Export($file, "PNG", $Width, $Height)
      Write-Output ("exported slide {0}: {1}" -f $i, $file)
    }
  }
  elseif ($Action -eq 'edit') {
    if ($Slide -lt 1 -or $Slide -gt $pres.Slides.Count) { Write-Error "slide $Slide out of range"; exit 3 }
    $sl = $pres.Slides.Item($Slide)
    $doneTitle = $false; $doneBody = $false
    if ($null -ne $Title) {
      if ($sl.Shapes.HasTitle) {
        $sl.Shapes.Title.TextFrame.TextRange.Text = $Title
        $doneTitle = $true
      }
    }
    if ($null -ne $Body) {
      for ($j = 1; $j -le $sl.Shapes.Count; $j++) {
        $sh = $sl.Shapes.Item($j)
        if ($sh.HasTextFrame -and $sh.TextFrame.HasText -and -not ($sh.Name -eq ($sl.Shapes.Title.Name) -and $sl.Shapes.HasTitle)) {
          $sh.TextFrame.TextRange.Text = $Body
          $doneBody = $true
          break
        }
      }
    }
    $pres.Save()
    Write-Output ("edited slide {0}: title={1} body={2}" -f $Slide, $doneTitle, $doneBody)
  }
}
catch {
  Write-Error ("COM error: " + $_.Exception.Message)
  $code = 3
  exit $code
}
finally {
  try { if ($pres) { $pres.Close() } } catch {}
  # Only quit when this call started PowerPoint; attaching to the user's running
  # instance must not close their open presentations.
  try { if ($app -and $weStarted) { $app.Quit() } } catch {}
  try { if ($pres) { [void][Runtime.InteropServices.Marshal]::FinalReleaseComObject($pres) } } catch {}
  try { if ($app) { [void][Runtime.InteropServices.Marshal]::FinalReleaseComObject($app) } } catch {}
  [GC]::Collect(); [GC]::WaitForPendingFinalizers()
  # Only clean up PowerPoint processes that we caused to start.
  Start-Sleep -Milliseconds 300
  foreach ($p in @(Get-Process POWERPNT -ErrorAction SilentlyContinue)) {
    if ($before -notcontains $p.Id) {
      try { $p.Kill() } catch {}
    }
  }
}
exit 0
