# 1t-code 安装脚本（Windows PowerShell）
# 用法：
#   powershell -ExecutionPolicy Bypass -File scripts\install.ps1
# 也可以直接运行独立安装程序 dist\1t-setup.exe
# 环境变量：
#   $env:ONE_T_VERSION        版本 tag（默认 v0.2.0）
#   $env:ONE_T_RELEASE_BASE   发布包下载基址（默认 GitHub Releases）
#   $env:ONE_T_INSTALL_DIR    安装目录（默认 $env:USERPROFILE\.local\bin）
param(
  [string]$Version = $(if ($env:ONE_T_VERSION) { $env:ONE_T_VERSION } else { "v0.2.0" }),
  [string]$Base = $(if ($env:ONE_T_RELEASE_BASE) { $env:ONE_T_RELEASE_BASE } else { "https://github.com/1Titan/1t-code/releases/download" }),
  [string]$InstallDir = $(if ($env:ONE_T_INSTALL_DIR) { $env:ONE_T_INSTALL_DIR } else { "$env:USERPROFILE\.local\bin" })
)
$ErrorActionPreference = "Stop"

$asset = "1t-windows-x64.exe"
$url = "$Base/$Version/$asset"
$tmp = Join-Path $env:TEMP ("1t-install-" + [guid]::NewGuid().ToString("N"))
New-Item -ItemType Directory -Path $tmp | Out-Null

try {
  Write-Host "下载 $url ..."
  $exePath = Join-Path $tmp "1t.exe"
  Invoke-WebRequest -Uri $url -OutFile $exePath -UseBasicParsing

  $shaPath = Join-Path $tmp "1t.sha256"
  try {
    Invoke-WebRequest -Uri "$url.sha256" -OutFile $shaPath -UseBasicParsing
    $expected = ((Get-Content $shaPath -Raw).Trim() -split "\s+")[0].ToLower()
    $actual = (Get-FileHash $exePath -Algorithm SHA256).Hash.ToLower()
    if ($expected -ne $actual) {
      throw "校验失败：期望 $expected，实际 $actual"
    }
    Write-Host "SHA-256 校验通过"
  } catch {
    if ($_.Exception.Message -like "校验失败*") { throw }
    Write-Host "提示：未找到 .sha256 校验文件，跳过校验"
  }

  New-Item -ItemType Directory -Path $InstallDir -Force | Out-Null
  $target = Join-Path $InstallDir "1t.exe"
  if (Test-Path $target) { Remove-Item -Force $target }
  Move-Item -Force $exePath $target
  Write-Host "已安装到 $target"

  $userPath = [Environment]::GetEnvironmentVariable("Path", "User")
  if ($null -eq $userPath) { $userPath = "" }
  $parts = $userPath -split ';' | Where-Object { $_ -ne "" }
  if (-not ($parts | Where-Object { $_.TrimEnd('\') -ieq $InstallDir.TrimEnd('\') })) {
    [Environment]::SetEnvironmentVariable("Path", (($parts + $InstallDir) -join ';'), "User")
    Write-Host "已把 $InstallDir 加入用户 PATH（新开终端生效）"
  }
  $env:Path = "$InstallDir;$env:Path"
  & $target --version
  Write-Host "完成！打开新终端后在任意项目中运行 1t 即可。"
} finally {
  Remove-Item -Recurse -Force $tmp -ErrorAction SilentlyContinue
}
