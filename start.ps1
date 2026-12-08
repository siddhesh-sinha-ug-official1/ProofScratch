# Launcher for ProofScratch on Windows (PowerShell 5.1+ / PowerShell 7+)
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

if ($Desktop -and $Lan) {
  Write-Host '[ProofScratch] Cannot combine -Desktop and -Lan. Use -Desktop for the native app or -Lan to host the web server on LAN.' -ForegroundColor Red
  exit 1
}

if (-not $PSBoundParameters.ContainsKey('Port') -and $env:PORT) {
  $parsedEnvPort = 0
  if (-not [int]::TryParse($env:PORT.Trim(), [ref]$parsedEnvPort)) {
    Write-Host "[ProofScratch] Invalid PORT environment variable '$($env:PORT)'. Expected an integer in 1..65535." -ForegroundColor Red
    exit 1
  }
  $Port = $parsedEnvPort
}

if ($Port -lt 1 -or $Port -gt 65535) {
  Write-Host "[ProofScratch] Invalid -Port '$Port'. Expected an integer in 1..65535." -ForegroundColor Red
  exit 1
}

$ProjectRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
$CacheRoot = Join-Path $ProjectRoot '.cache'
$TmpDir = Join-Path $CacheRoot 'tmp'
$PubCache = Join-Path $CacheRoot 'pub'
New-Item -ItemType Directory -Force -Path $TmpDir | Out-Null

# Read expected Lean toolchain dynamically from lean/lean-toolchain
$ToolchainFile = Join-Path $ProjectRoot 'lean\lean-toolchain'
$ToolchainSpec = 'leanprover/lean4:v4.33.1'
if (Test-Path $ToolchainFile) {
  $rawTc = Get-Content -Path $ToolchainFile -Raw
  if ($null -ne $rawTc) {
    $trimmedTc = $rawTc.Trim()
    if ($trimmedTc) { $ToolchainSpec = $trimmedTc }
  }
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
    & $FilePath @Arguments
    $script:LastNativeExitCode = [int]$LASTEXITCODE
  } finally {
    if ($pushed) { Pop-Location }
    $ErrorActionPreference = $prevEap
  }
}

function Find-FlutterBin {
  $cmd = Get-Command flutter -ErrorAction SilentlyContinue
  if ($cmd) { return $cmd.Source }
  return $null
}

$savedEnv = @{}
foreach ($varName in @('ELAN_HOME', 'TEMP', 'TMP', 'PUB_CACHE', 'PROOFSCRATCH_TMP_DIR', 'PATH', 'PORT', 'HOST')) {
  $savedEnv[$varName] = [Environment]::GetEnvironmentVariable($varName, 'Process')
}

try {
  # 1. Auto-detect ELAN_HOME (env override first, then standard %USERPROFILE%\.elan)
  if (-not $env:ELAN_HOME) {
    $UserElan = Join-Path $env:USERPROFILE '.elan'
    if (Test-Path $UserElan) {
      $env:ELAN_HOME = $UserElan
    }
  }

  if (-not $env:ELAN_HOME -or -not (Test-Path $env:ELAN_HOME)) {
    Write-Host '[ProofScratch] Lean 4 (elan) not found!' -ForegroundColor Red
    Write-Host 'Install elan from https://github.com/leanprover/elan/releases, then run:' -ForegroundColor Yellow
    Write-Host "  elan toolchain install $ToolchainSpec"
    Write-Host 'Then open a new PowerShell window and run .\start.ps1 again.'
    exit 1
  }

  $ToolchainBin = Join-Path $env:ELAN_HOME "toolchains\$ToolchainDirName\bin"
  $ElanBin = Join-Path $env:ELAN_HOME 'bin'
  $env:TEMP = $TmpDir
  $env:TMP = $TmpDir
  if (-not $env:PUB_CACHE) {
    New-Item -ItemType Directory -Force -Path $PubCache | Out-Null
    $env:PUB_CACHE = $PubCache
  }
  $env:PROOFSCRATCH_TMP_DIR = $TmpDir
  $env:PATH = "$ToolchainBin;$ElanBin;$env:PATH"

  # 2. Build Lean 4 engine if missing or -Rebuild requested
  $WorkerExe = Join-Path $ProjectRoot 'lean\.lake\build\bin\proofscratch-engine.exe'
  if ($Rebuild -or -not (Test-Path $WorkerExe)) {
    if (-not (Get-Command lake -ErrorAction SilentlyContinue)) {
      Write-Host "[ProofScratch] 'lake' not found on PATH. Install toolchain ${ToolchainSpec}:" -ForegroundColor Red
      Write-Host "  elan toolchain install $ToolchainSpec"
      exit 1
    }
    Write-Host "[ProofScratch] Building Lean engine ($ToolchainSpec) (~25s on first build)..." -ForegroundColor Cyan
    Invoke-Native -FilePath 'lake' -Arguments @('build') -WorkingDirectory (Join-Path $ProjectRoot 'lean')
    if ($script:LastNativeExitCode -ne 0) {
      Write-Host "[ProofScratch] lake build failed (exit code $($script:LastNativeExitCode))." -ForegroundColor Red
      exit $script:LastNativeExitCode
    }
  }

  # 3. Desktop mode: launch native Flutter Windows app directly
  if ($Desktop) {
    $Arch = if ($env:PROCESSOR_ARCHITECTURE -eq 'ARM64') { 'arm64' } else { 'x64' }
    $DesktopExe = Join-Path $ProjectRoot "app\build\windows\$Arch\runner\Release\proofscratch_app.exe"
    if ($Rebuild -or -not (Test-Path $DesktopExe)) {
      $FlutterBin = Find-FlutterBin
      if (-not $FlutterBin) {
        Write-Host '[ProofScratch] Flutter SDK not found on PATH.' -ForegroundColor Red
        Write-Host 'Install Flutter from https://docs.flutter.dev/get-started/install/windows'
        exit 1
      }
      Write-Host '[ProofScratch] Building native Windows Desktop app (~45s on first build)...' -ForegroundColor Cyan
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
    Write-Host 'Install Node.js 22 LTS from https://nodejs.org/ or run .\start.ps1 -Desktop.'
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
      Write-Host 'Install Flutter (https://docs.flutter.dev/get-started/install) and run:' -ForegroundColor Yellow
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

  $env:PORT = "$Port"
  if ($Lan) {
    $env:HOST = '0.0.0.0'
    Write-Host "[ProofScratch] Hosting on Wi-Fi LAN (0.0.0.0:$Port). Share any LAN URL printed below." -ForegroundColor Green
    Write-Host "               Local URL: http://127.0.0.1:$Port" -ForegroundColor Cyan
  } else {
    $targetHost = if ($savedEnv['HOST']) { $savedEnv['HOST'] } else { '127.0.0.1' }
    $env:HOST = $targetHost
    Write-Host "[ProofScratch] Starting server at http://${targetHost}:$Port ..." -ForegroundColor Green
  }
  Write-Host '               Press Ctrl+C to stop cleanly.' -ForegroundColor DarkGray
  Invoke-Native -FilePath 'node' -Arguments @((Join-Path $ProjectRoot 'server\index.mjs'))
  exit $script:LastNativeExitCode
} finally {
  foreach ($varName in $savedEnv.Keys) {
    [Environment]::SetEnvironmentVariable($varName, $savedEnv[$varName], 'Process')
  }
}
