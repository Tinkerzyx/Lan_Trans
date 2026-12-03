param([string]$Python = 'python', [switch]$SkipBuild)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot
if ($env:OS -ne 'Windows_NT') { throw 'Run this baseline on Windows with Windows PowerShell 5.1.' }
if (!(Get-Command $Python -ErrorAction SilentlyContinue)) { throw 'Python is unavailable. Pass -Python with its executable path; see docs/development.md.' }
& $Python -c "import sys, cryptography; print('Python:', sys.version); print('cryptography:', cryptography.__version__)"
if ($LASTEXITCODE) { throw 'Install test dependencies with: python -m pip install -r tests/requirements.txt' }

Push-Location $root
try {
    & "$root\tests\windows-sdk.ps1"
    & "$root\tests\transfer-journal.ps1"
    if (!$SkipBuild) { & "$root\build.ps1" }
    & "$root\build\bump-version.ps1" -Check
    & "$root\tests\branding.ps1"
    & "$root\package.ps1"
    foreach ($test in @('integration.py', 'lifecycle.py', 'instances.py', 'settings_policy.py', 'discovery.py', 'visibility.py')) {
        Write-Host "Running tests/$test"
        & $Python -X faulthandler (Join-Path "$root\tests" $test)
        $testExit = $LASTEXITCODE
        if ($testExit) { throw "Regression failed: $test (exit $testExit)" }
    }
    & "$root\tests\export-directory-stream.ps1" -Python $Python
    & "$root\tests\file-pair.ps1"
    $previousPeer = $env:LANTRANS_PEER_ENGINE_PATH
    $env:LANTRANS_PEER_ENGINE_PATH = "$root\build\print-peer\LanTrans.PrintPeer.dll"
    try {
        & $Python "$root\tests\image_pair.py"
        if ($LASTEXITCODE) { throw 'Actual encrypted image-pair transfer failed.' }
        & $Python "$root\tests\source_links.py"
        if ($LASTEXITCODE) { throw 'Source junction/cycle transfer regression failed.' }
    } finally { $env:LANTRANS_PEER_ENGINE_PATH = $previousPeer }
    Write-Host 'PASS Windows build, branding, lifecycle, discovery and real message/file/image transfer baseline'
} finally { Pop-Location }
