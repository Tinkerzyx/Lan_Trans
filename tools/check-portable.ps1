$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot
$vswhere = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio\Installer\vswhere.exe'
$installation = & $vswhere -latest -products '*' -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath
if (!$installation) { throw 'Install Visual Studio C++ desktop tools.' }
$devcmd = Join-Path $installation 'Common7\Tools\VsDevCmd.bat'
$output = Join-Path $root 'build\portable-windows'
[IO.Directory]::CreateDirectory($output) | Out-Null
$batch = @'
@echo off
call "__DEVCMD__" -no_logo -arch=x64
if errorlevel 1 exit /b 1
cl /nologo /EHsc /std:c++17 /utf-8 /W4 /WX /MT shared\engine\WirePacket.cpp tests\protocol\WirePacketTests.cpp /Fo:build\portable-windows\ /Fe:build\portable-windows\wire-tests.exe
if errorlevel 1 exit /b 1
build\portable-windows\wire-tests.exe tests\protocol\v1-packets.txt
if errorlevel 1 exit /b 1
cl /nologo /EHsc /std:c++17 /utf-8 /W4 /WX /MT shared\engine\IPDict.cpp tests\protocol\IPDictTests.cpp /Fo:build\portable-windows\ /Fe:build\portable-windows\ipdict-tests.exe
if errorlevel 1 exit /b 1
build\portable-windows\ipdict-tests.exe tests\protocol\ipdict-reference.txt
if errorlevel 1 exit /b 1
cl /nologo /TC /std:c11 /W4 /WX /MT /c tests\protocol\IPDictC11.c /Fo:build\portable-windows\IPDictC11.obj
if errorlevel 1 exit /b 1
cl /nologo /EHsc /std:c++17 /utf-8 /W4 /WX /MT shared\engine\IPDict.cpp build\portable-windows\IPDictC11.obj /Fo:build\portable-windows\ /Fe:build\portable-windows\ipdict-c11.exe
if errorlevel 1 exit /b 1
build\portable-windows\ipdict-c11.exe
if errorlevel 1 exit /b 1
cl /nologo /EHsc /std:c++17 /utf-8 /W4 /WX /MT shared\engine\Discovery.cpp shared\engine\DiscoveryWire.cpp shared\engine\WirePacket.cpp shared\engine\IPDict.cpp tests\discovery\DiscoveryTests.cpp /Fo:build\portable-windows\ /Fe:build\portable-windows\discovery-tests.exe
if errorlevel 1 exit /b 1
build\portable-windows\discovery-tests.exe
if errorlevel 1 exit /b 1
cl /nologo /TC /std:c11 /W4 /WX /MT /c tests\discovery\DiscoveryC11.c /Fo:build\portable-windows\DiscoveryC11.obj
if errorlevel 1 exit /b 1
cl /nologo /EHsc /std:c++17 /utf-8 /W4 /WX /MT shared\engine\Discovery.cpp shared\engine\DiscoveryWire.cpp shared\engine\WirePacket.cpp shared\engine\IPDict.cpp build\portable-windows\DiscoveryC11.obj /Fo:build\portable-windows\ /Fe:build\portable-windows\discovery-c11.exe
if errorlevel 1 exit /b 1
build\portable-windows\discovery-c11.exe
if errorlevel 1 exit /b 1
cl /nologo /EHsc /std:c++17 /utf-8 /W4 /WX /MT /c shared\engine\Crypto.cpp /Fo:build\portable-windows\Crypto.obj
if errorlevel 1 exit /b 1
cl /nologo /TC /std:c11 /W4 /WX /MT /c tests\crypto\CryptoC11.c /Fo:build\portable-windows\CryptoC11.obj
if errorlevel 1 exit /b 1
cl /nologo /EHsc /std:c++17 /utf-8 /W4 /WX /MT /c shared\engine\Chat.cpp /Fo:build\portable-windows\Chat.obj
if errorlevel 1 exit /b 1
cl /nologo /TC /std:c11 /W4 /WX /MT /c tests\chat\ChatC11.c /Fo:build\portable-windows\ChatC11.obj
if errorlevel 1 exit /b 1
cl /nologo /EHsc /std:c++17 /utf-8 /W4 /WX /MT shared\engine\FileWire.cpp tests\files\WireTests.cpp /Fo:build\portable-windows\ /Fe:build\portable-windows\file-wire.exe
if errorlevel 1 exit /b 1
build\portable-windows\file-wire.exe
if errorlevel 1 exit /b 1
cl /nologo /TC /std:c11 /W4 /WX /MT /c tests\files\FileC11.c /Fo:build\portable-windows\FileC11.obj
if errorlevel 1 exit /b 1
cl /nologo /EHsc /std:c++17 /utf-8 /W4 /WX /MT shared\engine\FileWire.cpp build\portable-windows\FileC11.obj /Fo:build\portable-windows\ /Fe:build\portable-windows\file-c11.exe
if errorlevel 1 exit /b 1
build\portable-windows\file-c11.exe
if errorlevel 1 exit /b 1
cl /nologo /TC /std:c11 /W4 /WX /MT /c tests\files\GrantScopeTests.c /Fo:build\portable-windows\GrantScopeTests.obj
if errorlevel 1 exit /b 1
cl /nologo /EHsc /std:c++17 /utf-8 /W4 /WX /MT shared\engine\FileWire.cpp build\portable-windows\GrantScopeTests.obj /Fo:build\portable-windows\ /Fe:build\portable-windows\grant-scope.exe
if errorlevel 1 exit /b 1
build\portable-windows\grant-scope.exe
exit /b %errorlevel%
'@
$path = Join-Path $output 'check.cmd'
# UTF-8 paths are supported by cmd after selecting its UTF-8 code page.
$batch = $batch.Replace('call "__DEVCMD__"', 'chcp 65001 >nul' + "`r`n" + 'call "__DEVCMD__"').Replace('__DEVCMD__', $devcmd)
[IO.File]::WriteAllText($path, $batch, [Text.UTF8Encoding]::new($false))
Push-Location $root
try {
    & cmd.exe /d /c ('"' + $path + '"')
    if ($LASTEXITCODE) { throw 'Windows portable protocol regression failed.' }
} finally { Pop-Location }
