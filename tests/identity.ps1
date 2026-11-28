$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot
$vswhere = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio\Installer\vswhere.exe'
$installation = & $vswhere -latest -products '*' -property installationPath
$msbuild = Join-Path $installation 'MSBuild\Current\Bin\MSBuild.exe'
$sdk = Get-ChildItem "${env:ProgramFiles(x86)}\Windows Kits\10\Lib" -Directory | Sort-Object Name -Descending | Select-Object -First 1 -ExpandProperty Name
& $msbuild "$PSScriptRoot\IdentityTests.vcxproj" /nologo /v:minimal /p:Configuration=Release /p:Platform=x64 "/p:WindowsTargetPlatformVersion=$sdk"
if ($LASTEXITCODE) { throw 'Identity test build failed.' }
& "$root\build\identity-tests\IdentityTests.exe"
if ($LASTEXITCODE) { throw 'Machine identity test failed.' }
$framework = Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319'
$helper = Join-Path $root 'build\identity-tests\InstanceLockHost.exe'
& "$framework\csc.exe" /nologo /target:exe /platform:x64 "/out:$helper" "$PSScriptRoot\InstanceLockHost.cs" "$root\app\RuntimeAssets.cs"
if ($LASTEXITCODE) { throw 'Instance lock test build failed.' }
$start = [Diagnostics.ProcessStartInfo]::new($helper, 'hold')
$start.UseShellExecute = $false
$start.CreateNoWindow = $true
$start.RedirectStandardInput = $true
$start.RedirectStandardOutput = $true
$holder = [Diagnostics.Process]::Start($start)
try {
    $line = $holder.StandardOutput.ReadLine()
    if ($line -ne 'locked') { throw 'Could not acquire machine-wide lock; exit the current new-version LanTrans before running this test.' }
    & $helper reject
    if ($LASTEXITCODE) { throw 'Second process acquired machine-wide singleton lock.' }
    $holder.StandardInput.WriteLine('release')
    if (!$holder.WaitForExit(5000) -or $holder.ExitCode) { throw 'Instance lock was not released.' }
    Write-Host 'PASS machine-wide named lock rejects a second process independently of port, EXE path and window visibility'
} finally { if (!$holder.HasExited) { $holder.Kill() }; $holder.Dispose() }
