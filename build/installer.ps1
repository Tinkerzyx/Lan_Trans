param([switch]$Offline)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot
$version = [IO.File]::ReadAllText((Join-Path $root 'VERSION.txt')).Trim()
$framework = Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319'
$output = Join-Path $root 'build\distribution'
[IO.Directory]::CreateDirectory($output) | Out-Null
& "$root\build\sign-release.ps1"
$references = @('System.dll','System.Core.dll','System.Xml.dll','System.Xml.Linq.dll','System.Windows.Forms.dll','System.Drawing.dll') | ForEach-Object { '/reference:' + (Join-Path $framework $_) }
$sources = @("$root\distribution\UpdateContract.cs", "$root\distribution\Launcher.cs", "$root\distribution\StartupRegistration.cs")
$resources = @("/resource:$root\assets\update-public-key.xml,LanTrans.UpdatePublicKey.xml", "/resource:$root\assets\LanTrans.ico,LanTrans.Icon.ico")
& "$framework\csc.exe" /nologo /target:winexe /platform:x64 /optimize+ /main:LanTrans.Distribution.Launcher "/out:$output\LanTrans.exe" "/win32icon:$root\assets\LanTrans.ico" @references @resources @sources "$root\build\ProductVersion.cs"
if ($LASTEXITCODE) { throw 'Launcher build failed.' }
$resources += @("/resource:$output\LanTrans.exe,LanTrans.Launcher.exe", "/resource:$root\dist\LanTrans-$version.exe,LanTrans.Payload.exe", "/resource:$root\build\release.xml,LanTrans.Release.xml")
& "$framework\csc.exe" /nologo /target:winexe /platform:x64 /optimize+ /main:LanTrans.Distribution.Installer "/out:$output\ManagedSetup.exe" "/win32icon:$root\assets\LanTrans.ico" @references @resources @sources "$root\distribution\Installer.cs" "$root\build\ProductVersion.cs"
if ($LASTEXITCODE) { throw 'Installer build failed.' }
$runtime = Join-Path $root 'vendor\dotnet\NDP48-x86-x64-AllOS-ENU.exe'
if ($Offline -and (!(Test-Path -LiteralPath $runtime) -or (Get-FileHash -LiteralPath $runtime).Hash -ne '0A3A390C47E639D0F7FC65B21195FEE6B7F65B066F80F70C60FAB191D14B7E40')) { throw 'Microsoft .NET Framework offline installer missing or unexpected SHA256; see docs/updates.md.' }
if ($Offline) { $signature = Get-AuthenticodeSignature -LiteralPath $runtime
if ($signature.Status -ne 'Valid' -or $signature.SignerCertificate.Subject -notmatch 'CN=Microsoft Corporation') { throw 'Microsoft runtime signature validation failed.' } }
$vswhere = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio\Installer\vswhere.exe'
$msbuild = & $vswhere -latest -products '*' -requires Microsoft.Component.MSBuild -find 'MSBuild\**\Bin\MSBuild.exe' | Select-Object -First 1
if (!$msbuild) { $installation = & $vswhere -latest -products '*' -property installationPath; $msbuild = Join-Path $installation 'MSBuild\Current\Bin\MSBuild.exe' }
$sdk = Get-ChildItem "${env:ProgramFiles(x86)}\Windows Kits\10\Lib" -Directory | Sort-Object Name -Descending | Select-Object -First 1 -ExpandProperty Name
$parts = $version.Split('.')
foreach ($offline in $(if ($Offline) { @($false,$true) } else { @($false) })) {
    $name = if ($offline) { "LanTrans-Setup-Offline-$version" } else { "LanTrans-Setup-$version" }
    $resource = Join-Path $output ($name + '.rc')
    $managed = (Join-Path $output 'ManagedSetup.exe').Replace('\','\\')
    $icon = (Join-Path $root 'assets\LanTrans.ico').Replace('\','\\')
    $manifest = (Join-Path $root 'distribution\bootstrap.manifest').Replace('\','\\')
    $runtimePath = $runtime.Replace('\','\\')
    $data = @"
#include <windows.h>
1 ICON "$icon"
1 24 "$manifest"
101 RCDATA "$managed"
"@
    if ($offline) { $data += "`r`n102 RCDATA `"$runtimePath`"" }
    $data += @"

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
      VALUE "FileDescription", "LanTrans Setup\0"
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
    [IO.File]::WriteAllText($resource, $data, [Text.Encoding]::Unicode)
    $intermediate = Join-Path $output ($name + '-obj')
    & $msbuild "$root\distribution\bootstrap.vcxproj" /nologo /v:minimal /p:Configuration=Release /p:Platform=x64 "/p:WindowsTargetPlatformVersion=$sdk" "/p:LanTransOutputDir=$root\dist" "/p:LanTransIntermediateDir=$intermediate" "/p:LanTransTargetName=$name" "/p:LanTransResourceFile=$resource"
    if ($LASTEXITCODE) { throw "Native installer build failed: $name" }
    Write-Host "Installer: $root\dist\$name.exe"
}
