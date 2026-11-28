$ErrorActionPreference='Stop'
$root=Split-Path $PSScriptRoot
$identity=[IO.File]::ReadAllText("$root\core\DeviceIdentity.cpp").Replace('#include "DeviceIdentity.h"','#include "../core/DeviceIdentity.h"')
$original='std::string DeviceIdentity::Local() { return FromComponents(MachineGuid(), SystemUuid()); }'
if(!$identity.Contains($original)){throw 'Identity fixture injection point changed'}
$identity=$identity.Replace($original,'std::string DeviceIdentity::Local() { return FromComponents("11111111-2222-4333-8444-555555555555", "66666666-7777-4888-9999-aaaaaaaaaaaa"); }')
[IO.File]::WriteAllText("$root\build\PrintPeerIdentity.cpp",$identity,[Text.UTF8Encoding]::new($false))
$output=Join-Path $root 'build\print-peer'
[IO.Directory]::CreateDirectory($output) | Out-Null
$vswhere=Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio\Installer\vswhere.exe';$installation=& $vswhere -latest -products '*' -property installationPath
$msbuild=Join-Path $installation 'MSBuild\Current\Bin\MSBuild.exe'
& $msbuild "$root\core\LanTrans.Engine.vcxproj" /nologo /v:minimal /m /p:Configuration=Release /p:Platform=x64 "/p:DeviceIdentitySource=$root\build\PrintPeerIdentity.cpp" "/p:OutDir=$output\" "/p:IntDir=$output\obj\" /p:TargetName=LanTrans.PrintPeer "/p:ForceImportBeforeCppTargets=$root\build\LanTrans.targets"
if($LASTEXITCODE){throw 'Print peer engine build failed'}
$env:LANTRANS_PEER_ENGINE_PATH=Join-Path $output 'LanTrans.PrintPeer.dll'
try {python "$root\tests\print_protocol_pair.py";if($LASTEXITCODE){throw 'Print control protocol test failed'}} finally {Remove-Item Env:\LANTRANS_PEER_ENGINE_PATH -ErrorAction SilentlyContinue}
