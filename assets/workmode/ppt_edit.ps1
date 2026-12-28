# Edit an existing PPTX with PowerPoint COM.
# Usage:
#   ppt_edit.ps1 -Path deck.pptx -ActionFile action.json
# Action JSON (one object):
#   { "action": "update_slide", "slide": 2, "title": "...", "bullets": ["..."], "notes": "..." }
#   { "action": "set_title", "slide": 2, "title": "..." }
#   { "action": "replace_text", "find": "old", "replace": "new" }
#   { "action": "add_slide", "afterSlide": 1, "title": "...", "bullets": ["..."], "notes": "...", "layout": "title_content" }
#   { "action": "delete_slide", "slide": 2 }
#   { "action": "set_layout", "slide": 2, "layout": "title_only" }   (or a 1-based CustomLayouts index)
# Writes a single JSON object to stdout:
#   {"ok":true,"action":"update_slide","summary":"...","affectedSlides":[2],"slideCount":3}
# Errors go to stderr. Exit codes: 0 ok, 2 PowerPoint not installed/unavailable, 3 COM/input error, 4 file not found.
param(
  [Parameter(Mandatory = $true)][string]$Path,
  [Parameter(Mandatory = $true)][string]$ActionFile
)

$ErrorActionPreference = 'Stop'
try {
  [Console]::OutputEncoding = New-Object System.Text.UTF8Encoding($false)
  $OutputEncoding = New-Object System.Text.UTF8Encoding($false)
} catch {}

$MsoTrue = -1
$MsoFalse = 0
$ppLayoutTitle = 1
$ppLayoutTitleOnly = 11
$ppLayoutBlank = 12

function Get-TitleShape($sl) {
  try { if ($sl.Shapes.HasTitle) { return $sl.Shapes.Title } } catch {}
  for ($j = 1; $j -le $sl.Shapes.Count; $j++) {
    $sh = $sl.Shapes.Item($j)
    try {
      $phType = $sh.PlaceholderFormat.Type
      if ($phType -eq 1 -or $phType -eq 3 -or $phType -eq 5) { return $sh }
    } catch {}
  }
  for ($j = 1; $j -le $sl.Shapes.Count; $j++) {
    $sh = $sl.Shapes.Item($j)
    if ($sh.Name -eq 'Title') { return $sh }
  }
  return $null
}

function Get-BodyShape($sl) {
  $titleName = $null
  $titleShape = Get-TitleShape $sl
  if ($titleShape) { $titleName = $titleShape.Name }
  for ($j = 1; $j -le $sl.Shapes.Count; $j++) {
    $sh = $sl.Shapes.Item($j)
    if ($sh.Name -eq 'Body') {
      try { if ($sh.HasTextFrame) { return $sh } } catch {}
    }
  }
  for ($j = 1; $j -le $sl.Shapes.Count; $j++) {
    $sh = $sl.Shapes.Item($j)
    if ($titleName -and $sh.Name -eq $titleName) { continue }
    try {
      if ($sh.HasTextFrame -and $sh.TextFrame.HasText) { return $sh }
    } catch {}
  }
  for ($j = 1; $j -le $sl.Shapes.Count; $j++) {
    $sh = $sl.Shapes.Item($j)
    if ($titleName -and $sh.Name -eq $titleName) { continue }
    try {
      if ($sh.HasTextFrame -and $sh.PlaceholderFormat.Type -eq 2) { return $sh }
    } catch {}
  }
  return $null
}

function Set-SlideNotes($sl, [string]$notes) {
  if ($null -eq $notes) { return }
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

function Add-BodyTextbox($sl, $bullets) {
  $tb = $sl.Shapes.AddTextbox(1, 56, 130, 848, 350)
  $tb.Name = 'Body'
  try { $tb.TextFrame.WordWrap = $MsoTrue } catch {}
  try { $tb.TextFrame.AutoSize = 0 } catch {}
  $lines = @()
  foreach ($it in @($bullets)) { if ($null -ne $it) { $lines += [string]$it } }
  $tb.TextFrame.TextRange.Text = ($lines -join "`r")
  try { $tb.TextFrame.TextRange.Font.Size = 20 } catch {}
  try {
    $tr = $tb.TextFrame.TextRange
    $tr.ParagraphFormat.Bullet.Visible = $MsoTrue
    $tr.ParagraphFormat.Bullet.Type = 1
    $tr.ParagraphFormat.SpaceAfter = 10
  } catch {}
  return $tb
}

function Set-TitleText($sl, [string]$title) {
  $ts = Get-TitleShape $sl
  if ($null -eq $ts) {
    $ts = $sl.Shapes.AddTextbox(1, 48, 24, 864, 80)
    $ts.Name = 'Title'
    try { $ts.TextFrame.WordWrap = $MsoTrue } catch {}
    try { $ts.TextFrame.TextRange.Font.Size = 30 } catch {}
  }
  $ts.TextFrame.TextRange.Text = $title
}

$result = $null
$exitCode = 0
$errMsg = $null
$notInstalled = $false
$fullPath = [System.IO.Path]::GetFullPath($Path)
$actionFull = [System.IO.Path]::GetFullPath($ActionFile)

if (-not (Test-Path -LiteralPath $fullPath)) {
  [Console]::Error.WriteLine("file not found: $fullPath")
  exit 4
}
if (-not (Test-Path -LiteralPath $actionFull)) {
  [Console]::Error.WriteLine("action file not found: $actionFull")
  exit 4
}

$before = @(Get-Process -Name POWERPNT -ErrorAction SilentlyContinue | ForEach-Object { $_.Id })
$weStarted = ($before.Count -eq 0)
$app = $null
$pres = $null

try {
  $rawText = [System.IO.File]::ReadAllText($actionFull, [System.Text.Encoding]::UTF8)
  if ([string]::IsNullOrWhiteSpace($rawText)) { throw 'action JSON is empty' }
  $act = ConvertFrom-Json -InputObject $rawText
  if ($null -eq $act -or -not $act.PSObject.Properties['action']) { throw 'action is required' }
  $action = [string]$act.action

  try {
    $app = New-Object -ComObject PowerPoint.Application
  } catch {
    $notInstalled = $true
    throw ("PowerPoint is not installed or not available: " + $_.Exception.Message)
  }
  try { $app.Visible = $MsoTrue } catch {}
  try {
    $pres = $app.Presentations.Open($fullPath, $MsoFalse, $MsoFalse, $MsoFalse)
  } catch {
    $pres = $app.Presentations.Open($fullPath, $MsoFalse, $MsoFalse, $MsoTrue)
  }
  if ($weStarted) {
    try { $app.WindowState = 2 } catch {}
  }

  $slideCount = $pres.Slides.Count
  $affected = New-Object System.Collections.ArrayList
  $summary = ''
  $changed = $true

  switch ($action) {
    'update_slide' {
      if (-not $act.PSObject.Properties['slide']) { throw 'slide is required' }
      $slideIdx = [int]$act.slide
      if ($slideIdx -lt 1 -or $slideIdx -gt $slideCount) { throw "slide $slideIdx out of range (1..$slideCount)" }
      $sl = $pres.Slides.Item($slideIdx)
      $parts = @()
      if ($act.PSObject.Properties['title'] -and $null -ne $act.title) {
        Set-TitleText $sl ([string]$act.title)
        $parts += 'title'
      }
      if ($act.PSObject.Properties['bullets'] -and $null -ne $act.bullets) {
        $body = Get-BodyShape $sl
        if ($null -eq $body) {
          [void](Add-BodyTextbox $sl $act.bullets)
        } else {
          $lines = @()
          foreach ($it in @($act.bullets)) { if ($null -ne $it) { $lines += [string]$it } }
          $body.TextFrame.TextRange.Text = ($lines -join "`r")
        }
        $parts += 'bullets'
      }
      if ($act.PSObject.Properties['notes'] -and $null -ne $act.notes) {
        Set-SlideNotes $sl ([string]$act.notes)
        $parts += 'notes'
      }
      if ($parts.Count -eq 0) { throw 'update_slide needs at least one of title, bullets, notes' }
      [void]$affected.Add($slideIdx)
      $summary = "updated slide $slideIdx (" + ($parts -join ', ') + ")"
    }
    'set_title' {
      if (-not $act.PSObject.Properties['slide']) { throw 'slide is required' }
      if (-not $act.PSObject.Properties['title']) { throw 'title is required' }
      $slideIdx = [int]$act.slide
      if ($slideIdx -lt 1 -or $slideIdx -gt $slideCount) { throw "slide $slideIdx out of range (1..$slideCount)" }
      $sl = $pres.Slides.Item($slideIdx)
      Set-TitleText $sl ([string]$act.title)
      [void]$affected.Add($slideIdx)
      $summary = "set title of slide $slideIdx"
    }
    'replace_text' {
      $find = if ($act.PSObject.Properties['find'] -and $null -ne $act.find) { [string]$act.find } else { '' }
      $replace = if ($act.PSObject.Properties['replace'] -and $null -ne $act.replace) { [string]$act.replace } else { '' }
      if (-not $find) { throw 'find is required' }
      $total = 0
      for ($i = 1; $i -le $slideCount; $i++) {
        $sl = $pres.Slides.Item($i)
        $slideChanged = $false
        for ($j = 1; $j -le $sl.Shapes.Count; $j++) {
          $sh = $sl.Shapes.Item($j)
          try {
            if ($sh.HasTextFrame -and $sh.TextFrame.HasText) {
              $tr = $sh.TextFrame.TextRange
              $t = [string]$tr.Text
              if ($t.Contains($find)) {
                $cnt = ([regex]::Matches($t, [regex]::Escape($find))).Count
                $tr.Text = $t.Replace($find, $replace)
                $total += $cnt
                $slideChanged = $true
              }
            }
          } catch {}
        }
        try {
          $np = $sl.NotesPage
          for ($k = 1; $k -le $np.Shapes.Count; $k++) {
            $sh = $np.Shapes.Item($k)
            try {
              if ($sh.HasTextFrame -and $sh.TextFrame.HasText -and $sh.PlaceholderFormat.Type -eq 2) {
                $tr = $sh.TextFrame.TextRange
                $t = [string]$tr.Text
                if ($t.Contains($find)) {
                  $cnt = ([regex]::Matches($t, [regex]::Escape($find))).Count
                  $tr.Text = $t.Replace($find, $replace)
                  $total += $cnt
                  $slideChanged = $true
                }
              }
            } catch {}
          }
        } catch {}
        if ($slideChanged) { [void]$affected.Add($i) }
      }
      if ($total -eq 0) { $changed = $false }
      $summary = "replaced $total occurrence(s) of '$find'"
    }
    'add_slide' {
      $title = if ($act.PSObject.Properties['title'] -and $null -ne $act.title) { [string]$act.title } else { '' }
      $subtitle = if ($act.PSObject.Properties['subtitle'] -and $null -ne $act.subtitle) { [string]$act.subtitle } else { '' }
      $notes = if ($act.PSObject.Properties['notes'] -and $null -ne $act.notes) { [string]$act.notes } else { '' }
      $bullets = @()
      if ($act.PSObject.Properties['bullets'] -and $null -ne $act.bullets) {
        foreach ($b in @($act.bullets)) { if ($null -ne $b -and ([string]$b).Trim().Length -gt 0) { $bullets += [string]$b } }
      }
      $layout = if ($act.PSObject.Properties['layout'] -and $act.layout) { [string]$act.layout } else { 'title_content' }
      $pos = $slideCount + 1
      if ($act.PSObject.Properties['afterSlide'] -and $null -ne $act.afterSlide) {
        $pos = [int]$act.afterSlide + 1
        if ($pos -lt 1) { $pos = 1 }
        if ($pos -gt $slideCount + 1) { $pos = $slideCount + 1 }
      }
      if ($layout -eq 'blank') {
        $sl = $pres.Slides.Add($pos, $ppLayoutBlank)
      } elseif ($layout -eq 'title' -or $layout -eq 'section') {
        $sl = $pres.Slides.Add($pos, $ppLayoutTitle)
        $titleName = $null
        if ($sl.Shapes.HasTitle) {
          $sl.Shapes.Title.TextFrame.TextRange.Text = $title
          $titleName = $sl.Shapes.Title.Name
          try { $sl.Shapes.Title.TextFrame.TextRange.Font.Size = 40 } catch {}
        }
        if ($subtitle) {
          for ($j = 1; $j -le $sl.Shapes.Count; $j++) {
            $sh = $sl.Shapes.Item($j)
            if ($titleName -and $sh.Name -eq $titleName) { continue }
            try {
              if ($sh.HasTextFrame) { $sh.TextFrame.TextRange.Text = $subtitle; break }
            } catch {}
          }
        }
      } else {
        $sl = $pres.Slides.Add($pos, $ppLayoutTitleOnly)
        if ($sl.Shapes.HasTitle) {
          $sl.Shapes.Title.TextFrame.TextRange.Text = $title
          try { $sl.Shapes.Title.TextFrame.TextRange.Font.Size = 30 } catch {}
        }
        if ($bullets.Count -gt 0) { [void](Add-BodyTextbox $sl $bullets) }
      }
      Set-SlideNotes $sl $notes
      [void]$affected.Add($pos)
      $summary = "added slide at position $pos"
    }
    'delete_slide' {
      if (-not $act.PSObject.Properties['slide']) { throw 'slide is required' }
      $slideIdx = [int]$act.slide
      if ($slideIdx -lt 1 -or $slideIdx -gt $slideCount) { throw "slide $slideIdx out of range (1..$slideCount)" }
      if ($slideCount -le 1) { throw 'cannot delete the only slide' }
      $pres.Slides.Item($slideIdx).Delete()
      $newCount = $pres.Slides.Count
      $neighbor = if ($slideIdx -gt $newCount) { $newCount } else { $slideIdx }
      [void]$affected.Add($neighbor)
      $summary = "deleted slide $slideIdx (now $newCount slides)"
    }
    'set_layout' {
      if (-not $act.PSObject.Properties['slide']) { throw 'slide is required' }
      if (-not $act.PSObject.Properties['layout'] -or $null -eq $act.layout) { throw 'layout is required' }
      $slideIdx = [int]$act.slide
      if ($slideIdx -lt 1 -or $slideIdx -gt $slideCount) { throw "slide $slideIdx out of range (1..$slideCount)" }
      $sl = $pres.Slides.Item($slideIdx)
      $layoutRaw = $act.layout
      $layouts = $pres.SlideMaster.CustomLayouts
      $target = $null
      $layoutStr = [string]$layoutRaw
      if ($layoutRaw -is [int] -or $layoutRaw -is [long] -or $layoutRaw -is [double] -or $layoutStr -match '^\d+$') {
        $li = [int]$layoutStr
        if ($li -ge 1 -and $li -le $layouts.Count) { $target = $layouts.Item($li) }
        if ($null -eq $target) { throw "layout index $li out of range (1..$($layouts.Count))" }
      } else {
        $patterns = @{
          'title'         = '^(title slide|标题幻灯片)$'
          'section'       = '^(section header|节标题)$'
          'title_only'    = '^(title only|仅标题)$'
          'title_content' = '^(title and content|标题和内容)$'
          'blank'         = '^(blank|空白)$'
          'two_content'   = '^(two content|两栏内容|两项内容)$'
        }
        $pat = if ($patterns.ContainsKey($layoutStr)) { $patterns[$layoutStr] } else { $layoutStr }
        for ($k = 1; $k -le $layouts.Count; $k++) {
          $cl = $layouts.Item($k)
          if ($cl.Name -match $pat) { $target = $cl; break }
        }
        if ($null -eq $target) {
          $names = @()
          for ($k = 1; $k -le $layouts.Count; $k++) { $names += ("" + $k + ":" + $layouts.Item($k).Name) }
          throw ("layout '$layoutStr' not found; available: " + ($names -join ', '))
        }
      }
      $sl.CustomLayout = $target
      [void]$affected.Add($slideIdx)
      $summary = "set layout of slide $slideIdx to '" + $target.Name + "'"
    }
    default { throw "unsupported action: $action" }
  }

  if ($changed) { $pres.Save() }
  $result = [ordered]@{
    ok             = $true
    action         = $action
    summary        = $summary
    affectedSlides = $affected
    slideCount     = $pres.Slides.Count
  }
} catch {
  if ($exitCode -eq 0) {
    if ($notInstalled) {
      $exitCode = 2
      $errMsg = "PowerPoint is not installed or not available: " + $_.Exception.Message
    } else {
      $exitCode = 3
      $errMsg = "PPT edit failed: " + $_.Exception.Message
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
