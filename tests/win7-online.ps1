$ErrorActionPreference='Stop'
$root=Split-Path $PSScriptRoot
$directory=Join-Path $root ('build\win7-online-check-'+[Guid]::NewGuid().ToString('N').Substring(0,8)); [IO.Directory]::CreateDirectory($directory) | Out-Null
$key=(Join-Path $root 'build\win7\public-key.bin').Replace('\','\\'); $rc=Join-Path $directory 'online.rc'
[IO.File]::WriteAllText($rc,"#include <windows.h>`r`n102 RCDATA `"$key`"`r`n",[Text.Encoding]::Unicode)
$vswhere=Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio\Installer\vswhere.exe'; $installation=& $vswhere -latest -products '*' -property installationPath
$msbuild=Join-Path $installation 'MSBuild\Current\Bin\MSBuild.exe'; $sdk=Get-ChildItem "${env:ProgramFiles(x86)}\Windows Kits\10\Lib" -Directory | Sort-Object Name -Descending | Select-Object -First 1 -ExpandProperty Name
& $msbuild "$root\win7\transaction-tests.vcxproj" /nologo /v:minimal /p:Configuration=Release /p:Platform=x64 "/p:WindowsTargetPlatformVersion=$sdk" "/p:LanTransFixtureDir=$directory" /p:LanTransFixtureName=online "/p:LanTransFixtureResource=$rc"
if($LASTEXITCODE){throw 'Win7 online probe build failed.'}
$env:LANTRANS_WIN7_TEST_UPDATE_ROOT=Join-Path $directory 'updates'
try { & "$directory\online.exe" --online-check ([IO.File]::ReadAllText("$root\VERSION.txt").Trim()); if($LASTEXITCODE){throw 'Win7 online update verification failed.'} }
finally { Remove-Item Env:\LANTRANS_WIN7_TEST_UPDATE_ROOT -ErrorAction SilentlyContinue }
