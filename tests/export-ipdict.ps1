param([switch]$UpdateFixtures)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot
if (!(Test-Path "$root\upstream\ipmsg-master\x64\lib\TLib.lib")) { throw 'Run build.ps1 -CoreOnly first to build the reference TLib.' }
$vswhere = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio\Installer\vswhere.exe'
$msbuild = & $vswhere -latest -products '*' -requires Microsoft.Component.MSBuild -find 'MSBuild\**\Bin\MSBuild.exe' | Select-Object -First 1
if (!$msbuild) {
    $installation = & $vswhere -latest -products '*' -property installationPath
    if ($installation) { $msbuild = Join-Path $installation 'MSBuild\Current\Bin\MSBuild.exe' }
}
if (!$msbuild) { throw 'Visual Studio MSBuild is unavailable.' }
$sdk = & "$root\build\windows-sdk.ps1"
& $msbuild "$PSScriptRoot\protocol-reference.vcxproj" /nologo /v:minimal /p:Configuration=Release /p:Platform=x64 "/p:WindowsTargetPlatformVersion=$sdk"
if ($LASTEXITCODE) { throw 'Reference serializer build failed.' }
$generated = "$root\build\protocol-reference\ipdict-reference.txt"
& "$root\build\protocol-reference\ExportIPDict.exe" $generated
if ($LASTEXITCODE) { throw 'Reference serializer export failed.' }
$fixture = "$PSScriptRoot\protocol\ipdict-reference.txt"
if ($UpdateFixtures) { Copy-Item -LiteralPath $generated -Destination $fixture }
if (!(Test-Path $fixture) -or (Get-FileHash $generated).Hash -ne (Get-FileHash $fixture).Hash) { throw 'Reference fixtures differ; inspect before intentionally regenerating with -UpdateFixtures.' }
Write-Host 'PASS checked-in reference bytes match the Windows upstream serializer'
