$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot
& "$root\build\version.ps1"
$version = [IO.File]::ReadAllText("$root\VERSION.txt").Trim()
$output = Join-Path $root 'build\win7'
[IO.Directory]::CreateDirectory($output) | Out-Null
if (!(Test-Path -LiteralPath "$root\build\native\LanTrans.Engine.dll")) { throw 'Build native engine first.' }
$icon = "$root\assets\LanTrans.ico".Replace('\','\\')
$engine = "$root\build\native\LanTrans.Engine.dll".Replace('\','\\')
$manifest = "$root\win7\client.manifest".Replace('\','\\')
$rsa = [Security.Cryptography.RSACryptoServiceProvider]::new(); $rsa.PersistKeyInCsp = $false
try { $rsa.FromXmlString([IO.File]::ReadAllText("$root\assets\update-public-key.xml")); [IO.File]::WriteAllBytes("$output\public-key.bin",$rsa.ExportCspBlob($false)) } finally { $rsa.Dispose() }
$publicKey = "$output\public-key.bin".Replace('\','\\')
$parts = $version.Split('.')
$rc = @"
#include <windows.h>
1 ICON "$icon"
1 24 "$manifest"
101 RCDATA "$engine"
102 RCDATA "$publicKey"
1 VERSIONINFO
FILEVERSION $($parts[0]),$($parts[1]),$($parts[2]),0
PRODUCTVERSION $($parts[0]),$($parts[1]),$($parts[2]),0
FILEFLAGSMASK 0x3fL
FILEFLAGS 0
FILEOS 0x40004L
FILETYPE 1
BEGIN
 BLOCK "StringFileInfo"
 BEGIN
  BLOCK "040904b0"
  BEGIN
   VALUE "FileDescription", "LanTrans Win7\0"
   VALUE "ProductName", "LanTrans\0"
   VALUE "FileVersion", "$version.0\0"
   VALUE "ProductVersion", "$version\0"
  END
 END
 BLOCK "VarFileInfo"
 BEGIN
  VALUE "Translation", 0x409, 1200
 END
END
"@
[IO.File]::WriteAllText("$output\client.rc",$rc,[Text.Encoding]::Unicode)
$vswhere = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio\Installer\vswhere.exe'
$installation = & $vswhere -latest -products '*' -property installationPath
$msbuild = Join-Path $installation 'MSBuild\Current\Bin\MSBuild.exe'
$sdk = Get-ChildItem "${env:ProgramFiles(x86)}\Windows Kits\10\Lib" -Directory | Sort-Object Name -Descending | Select-Object -First 1 -ExpandProperty Name
& $msbuild "$PSScriptRoot\client.vcxproj" /nologo /v:minimal /p:Configuration=Release /p:Platform=x64 "/p:WindowsTargetPlatformVersion=$sdk"
if ($LASTEXITCODE) { throw 'Win7 client build failed.' }
$client = "$output\LanTrans-Win7.exe".Replace('\','\\')
$setupRc = $rc.Replace("101 RCDATA `"$engine`"", "101 RCDATA `"$client`"").Replace('LanTrans Win7\0','LanTrans Win7 Setup\0')
[IO.File]::WriteAllText("$output\setup.rc",$setupRc,[Text.Encoding]::Unicode)
& $msbuild "$PSScriptRoot\setup.vcxproj" /nologo /v:minimal /p:Configuration=Release /p:Platform=x64 "/p:WindowsTargetPlatformVersion=$sdk"
if ($LASTEXITCODE) { throw 'Win7 installer build failed.' }
