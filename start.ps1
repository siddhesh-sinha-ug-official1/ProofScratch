# One-command launcher for ProofScratch on Windows (PowerShell 5.1+ / PowerShell 7+)
#   powershell -ExecutionPolicy Bypass -File .\start.ps1           -> Local Web App (http://127.0.0.1:4317)
#   powershell -ExecutionPolicy Bypass -File .\start.ps1 -Desktop  -> Native Windows Desktop App (direct Lean 4, no Node)
#   powershell -ExecutionPolicy Bypass -File .\start.ps1 -Lan      -> Host on Wi-Fi LAN for classrooms & study groups
#   Add -Rebuild to force recompiling Lean and/or Flutter after `git pull`.
param(
  [switch]$Desktop,
  [switch]$Lan,
  [switch]$Rebuild,
  [int]$Port = 4317
)

$ErrorActionPreference = 'Stop'

if ($Port -lt 1 -or $Port -gt 65535) {
  Write-Host "[ProofScratch] Invalid -Port '$Port'. Expected an integer in 1..65535." -ForegroundColor Red
  exit 1
}

$ProjectRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
$CacheRoot = Join-Path $ProjectRoot '.cache'
$TmpDir = Join-Path $CacheRoot 'tmp'
$PubCache = Join-Path $CacheRoot 'pub'
New-Item -ItemType Directory -Force -Path $TmpDir, $PubCache | Out-Null

# Read expected Lean toolchain dynamically from lean/lean-toolchain
$ToolchainFile = Join-Path $ProjectRoot 'lean\lean-toolchain'
$ToolchainSpec = 'leanprover/lean4:v4.33.1'
if (Test-Path $ToolchainFile) {
  $rawTc = (Get-Content -Path $ToolchainFile -Raw).Trim()
  if ($rawTc) { $ToolchainSpec = $rawTc }
}
$ToolchainDirName = $ToolchainSpec.Replace('/', '--').Replace(':', '---')

$script:LastNativeExitCode = 0

function Invoke-Native {
  param(
    [Parameter(Mandatory = $true)][string]$FilePath,
    [string[]]$Arguments = @(),
    [string]$WorkingDirectory = ''
  )
  $prevEap = $ErrorActionPreference
  $ErrorActionPreference = 'Continue'
  $pushed = $false
  try {
    if ($WorkingDirectory) {
      Push-Location $WorkingDirectory
      $pushed = $true
    }
    # Invoke directly without piping through Out-Host so child tools keep a live TTY
    # (enabling Flutter/Lake progress spinners and ANSI output) without capturing stdout.
    & $FilePath @Arguments
    $script:LastNativeExitCode = [int]$LASTEXITCODE
  } finally {
    if ($pushed) { Pop-Location }
    $ErrorActionPreference = $prevEap
  }
}

# 1. Auto-detect ELAN_HOME (env override first, then standard %USERPROFILE%\.elan)
if (-not $env:ELAN_HOME) {
  $UserElan = Join-Path $env:USERPROFILE '.elan'
  if (Test-Path $UserElan) {
    $env:ELAN_HOME = $UserElan
  }
}

if (-not $env:ELAN_HOME -or -not (Test-Path $env:ELAN_HOME)) {
  Write-Host '[ProofScratch] Lean 4 (elan) not found!' -ForegroundColor Red
  Write-Host "Install elan from https://github.com/leanprover/elan/releases, then run:" -ForegroundColor Yellow
  Write-Host "  elan toolchain install $ToolchainSpec"
  Write-Host 'Then open a new PowerShell window and run .\start.ps1 again.'
  exit 1
}

$ToolchainBin = Join-Path $env:ELAN_HOME "toolchains\$ToolchainDirName\bin"
$ElanBin = Join-Path $env:ELAN_HOME 'bin'
$env:TEMP = $TmpDir
$env:TMP = $TmpDir
$env:PUB_CACHE = $PubCache
$env:PROOFSCRATCH_TMP_DIR = $TmpDir
$env:PATH = "$ToolchainBin;$ElanBin;$env:PATH"

if (-not (Get-Command lake -ErrorAction SilentlyContinue)) {
  Write-Host "[ProofScratch] 'lake' not found on PATH. Install toolchain ${ToolchainSpec}:" -ForegroundColor Red
  Write-Host "  elan toolchain install $ToolchainSpec"
  exit 1
}

# 2. Build Lean 4 engine if missing or -Rebuild requested
$WorkerExe = Join-Path $ProjectRoot 'lean\.lake\build\bin\proofscratch-engine.exe'
if ($Rebuild -or -not (Test-Path $WorkerExe)) {
  Write-Host "[ProofScratch] Building Lean engine ($ToolchainSpec) (~25s on first build)..." -ForegroundColor Cyan
  Invoke-Native -FilePath 'lake' -Arguments @('build') -WorkingDirectory (Join-Path $ProjectRoot 'lean')
  if ($script:LastNativeExitCode -ne 0) {
    Write-Host "[ProofScratch] lake build failed (exit code $($script:LastNativeExitCode))." -ForegroundColor Red
    exit $script:LastNativeExitCode
  }
}

function Find-FlutterBin {
  $cmd = Get-Command flutter -ErrorAction SilentlyContinue
  if ($cmd) { return $cmd.Source }
  return $null
}

# 3. Desktop mode: launch native Flutter Windows app directly (zero Node.js needed)
if ($Desktop) {
  $Arch = if ($env:PROCESSOR_ARCHITECTURE -eq 'ARM64') { 'arm64' } else { 'x64' }
  $DesktopExe = Join-Path $ProjectRoot "app\build\windows\$Arch\runner\Release\proofscratch_app.exe"
  if ($Rebuild -or -not (Test-Path $DesktopExe)) {
    $FlutterBin = Find-FlutterBin
    if (-not $FlutterBin) {
      Write-Host '[ProofScratch] Flutter SDK not found on PATH.' -ForegroundColor Red
      Write-Host 'Install Flutter 3.50.1 from https://docs.flutter.dev/get-started/install/windows'
      exit 1
    }
    Write-Host '[ProofScratch] Building native Windows Desktop app (~45s on first C++ & AOT build)...' -ForegroundColor Cyan
    Invoke-Native -FilePath $FlutterBin -Arguments @('build', 'windows', '--release', '--suppress-analytics') -WorkingDirectory (Join-Path $ProjectRoot 'app')
    if ($script:LastNativeExitCode -ne 0) {
      Write-Host "[ProofScratch] flutter build windows failed (exit code $($script:LastNativeExitCode))." -ForegroundColor Red
      exit $script:LastNativeExitCode
    }
  }
  Write-Host "[ProofScratch] Launching Windows Desktop app: $DesktopExe" -ForegroundColor Green
  Start-Process -FilePath $DesktopExe -WorkingDirectory $ProjectRoot
  exit 0
}

# 4. Web / LAN Server mode: verify Node.js >= 22 and offline Flutter Web bundle
if (-not (Get-Command node -ErrorAction SilentlyContinue)) {
  Write-Host '[ProofScratch] Node.js 22+ not found on PATH.' -ForegroundColor Red
  Write-Host 'Install Node.js 22 LTS from https://nodejs.org/ or run .\start.ps1 -Desktop (zero Node needed).'
  exit 1
}

$prevEap = $ErrorActionPreference
$ErrorActionPreference = 'Continue'
$nodeMajorRaw = (& node -p "process.versions.node.split('.')[0]" 2>$null)
$ErrorActionPreference = $prevEap
$nodeMajor = 0
if (-not [int]::TryParse(($nodeMajorRaw | Out-String).Trim(), [ref]$nodeMajor) -or $nodeMajor -lt 22) {
  Write-Host "[ProofScratch] Node.js >= 22 is required (detected major version: $nodeMajor)." -ForegroundColor Red
  exit 1
}

$WebIndex = Join-Path $ProjectRoot 'app\build\web\index.html'
if ($Rebuild -or -not (Test-Path $WebIndex)) {
  $FlutterBin = Find-FlutterBin
  if (-not $FlutterBin) {
    Write-Host '[ProofScratch] Flutter Web bundle not built yet and Flutter SDK not found on PATH.' -ForegroundColor Red
    Write-Host 'Install Flutter 3.50.1 (https://docs.flutter.dev/get-started/install) and run:' -ForegroundColor Yellow
    Write-Host '  cd app; flutter build web --release --no-web-resources-cdn --suppress-analytics'
    exit 1
  }
  Write-Host '[ProofScratch] Building offline Flutter Web UI bundle (~30s on first build)...' -ForegroundColor Cyan
  Invoke-Native -FilePath $FlutterBin -Arguments @('build', 'web', '--release', '--no-web-resources-cdn', '--suppress-analytics') -WorkingDirectory (Join-Path $ProjectRoot 'app')
  if ($script:LastNativeExitCode -ne 0) {
    Write-Host "[ProofScratch] flutter build web failed (exit code $($script:LastNativeExitCode))." -ForegroundColor Red
    exit $script:LastNativeExitCode
  }
}

$prevPort = $env:PORT
$prevHost = $env:HOST
try {
  $env:PORT = "$Port"
  if ($Lan) {
    $env:HOST = '0.0.0.0'
    Write-Host "[ProofScratch] Hosting on Wi-Fi LAN (0.0.0.0:$Port) — share any LAN URL printed below." -ForegroundColor Green
    Write-Host "               Local URL: http://127.0.0.1:$Port" -ForegroundColor Cyan
  } else {
    $env:HOST = '127.0.0.1'
    Write-Host "[ProofScratch] Starting server at http://127.0.0.1:$Port ..." -ForegroundColor Green
  }
  Write-Host '               Press Ctrl+C to stop cleanly.' -ForegroundColor DarkGray
  Invoke-Native -FilePath 'node' -Arguments @((Join-Path $ProjectRoot 'server\index.mjs'))
  exit $script:LastNativeExitCode
} finally {
  $env:PORT = $prevPort
  $env:HOST = $prevHost
}
