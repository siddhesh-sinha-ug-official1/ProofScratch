<#
.SYNOPSIS
  Builds a standalone Windows x64 installer (proofscratch-windows-x64-setup.exe)
  and portable archive (proofscratch-windows-x64.zip) bundling ProofScratch with
  its minimal Init-only Lean 4 runtime sysroot (no elan or Node.js needed).
#>
param(
  [string]$Version = '1.2.0',
  [string]$OutDir = '',
  [switch]$SkipBuild
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
if ([string]::IsNullOrWhiteSpace($OutDir)) {
  $OutDir = Join-Path $RepoRoot 'dist'
}
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null

if (-not $SkipBuild) {
  Write-Host '[1/4] Building Lean 4 engine...'
  Push-Location (Join-Path $RepoRoot 'lean')
  try {
    lake build
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
  } finally {
    Pop-Location
  }

  Write-Host '[2/4] Building Flutter Windows release...'
  Push-Location (Join-Path $RepoRoot 'app')
  try {
    flutter pub get --enforce-lockfile
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
    flutter build windows --release --suppress-analytics
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
  } finally {
    Pop-Location
  }
}

Write-Host '[3/4] Staging standalone bundle with minimal Init-only Lean sysroot...'
$stage = Join-Path $OutDir 'proofscratch-windows-x64'
if (Test-Path $stage) { Remove-Item -Recurse -Force $stage }
$sysroot = Join-Path $stage 'lean\sysroot'
New-Item -ItemType Directory -Force -Path $stage, "$stage\lean\.lake\build\bin", "$stage\lean\.lake\build\lib", "$sysroot\bin", "$sysroot\lib\lean" | Out-Null

$releaseRunner = Join-Path $RepoRoot 'app\build\windows\x64\runner\Release'
if (-not (Test-Path (Join-Path $releaseRunner 'proofscratch_app.exe'))) {
  throw "Flutter Windows release binary not found at $releaseRunner. Run without -SkipBuild."
}
Copy-Item -Recurse "$releaseRunner\*" $stage
Copy-Item (Join-Path $RepoRoot 'lean\lean-toolchain'), (Join-Path $RepoRoot 'lean\lakefile.toml') "$stage\lean\"
Copy-Item (Join-Path $RepoRoot 'lean\.lake\build\bin\proofscratch-engine.exe') "$stage\lean\.lake\build\bin\"
Copy-Item -Recurse (Join-Path $RepoRoot 'lean\.lake\build\lib\lean') "$stage\lean\.lake\build\lib\lean"

$tcRaw = ((Get-Content -Path (Join-Path $RepoRoot 'lean\lean-toolchain') -Raw) + '').Trim()
if ([string]::IsNullOrWhiteSpace($tcRaw)) {
  throw 'lean/lean-toolchain is empty.'
}
$tcDirName = $tcRaw.Replace('/', '--').Replace(':', '---')
$elanHome = if (-not [string]::IsNullOrWhiteSpace($env:ELAN_HOME)) { $env:ELAN_HOME } else { Join-Path $env:USERPROFILE '.elan' }
$tcRoot = Join-Path (Join-Path $elanHome 'toolchains') $tcDirName
if (-not (Test-Path $tcRoot)) {
  throw "Lean toolchain directory not found at $tcRoot"
}

Get-ChildItem "$tcRoot\bin\*.dll" | Where-Object {
  ($_.Name -notlike 'libLLVM-*.dll') -and ($_.Name -notin @('libclang-cpp.dll', 'libLake_shared.dll'))
} | Copy-Item -Destination "$sysroot\bin\"
Copy-Item "$tcRoot\lib\lean\Init.olean*" "$sysroot\lib\lean\"
$initSrc = Join-Path $tcRoot 'lib\lean\Init'
$initDst = Join-Path $sysroot 'lib\lean\Init'
Get-ChildItem $initSrc -Recurse -File -Filter '*.olean*' | ForEach-Object {
  $rel = $_.FullName.Substring($initSrc.Length + 1)
  $destFile = Join-Path $initDst $rel
  $destDir = Split-Path $destFile -Parent
  if (-not (Test-Path $destDir)) { New-Item -ItemType Directory -Force -Path $destDir | Out-Null }
  Copy-Item $_.FullName $destFile
}

Copy-Item (Join-Path $RepoRoot 'LICENSE'), (Join-Path $RepoRoot 'NOTICE'), (Join-Path $RepoRoot 'CREDITS.md'), (Join-Path $RepoRoot 'README.md') $stage

$zipPath = Join-Path $OutDir 'proofscratch-windows-x64.zip'
Compress-Archive -Path $stage -DestinationPath $zipPath -Force
Write-Host "Portable archive written: $zipPath"

Write-Host '[4/4] Compiling Inno Setup installer (.exe)...'
$iscc = Get-Command 'iscc.exe' -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Source -First 1
if (-not $iscc) {
  $candidates = @(
    (Join-Path ${env:ProgramFiles(x86)} 'Inno Setup 6\ISCC.exe'),
    (Join-Path $env:ProgramFiles 'Inno Setup 6\ISCC.exe'),
    (Join-Path $env:LOCALAPPDATA 'Programs\Inno Setup 6\ISCC.exe')
  )
  $iscc = $candidates | Where-Object { $_ -and (Test-Path $_) } | Select-Object -First 1
}
if (-not $iscc) {
  Write-Warning 'Inno Setup 6 (ISCC.exe) not found. Install Inno Setup 6 to compile proofscratch-windows-x64-setup.exe locally (GitHub Releases builds it automatically).'
  exit 0
}

$issPath = Join-Path $RepoRoot 'scripts\windows_installer.iss'
& $iscc "/DAppVersion=$Version" "/DStageDir=$stage" "/DOutputDir=$OutDir" "/DOutputBaseName=proofscratch-windows-x64-setup" $issPath
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
Write-Host "Installer written: $(Join-Path $OutDir 'proofscratch-windows-x64-setup.exe')"
