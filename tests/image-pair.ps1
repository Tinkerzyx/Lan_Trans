$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot
$identity = [IO.File]::ReadAllText((Join-Path $root 'core\DeviceIdentity.cpp'))
$identity = $identity.Replace('#include "DeviceIdentity.h"', '#include "../core/DeviceIdentity.h"')
$original = 'std::string DeviceIdentity::Local() { return FromComponents(MachineGuid(), SystemUuid()); }'
if (!$identity.Contains($original)) { throw 'Test identity injection point changed.' }
$identity = $identity.Replace($original, 'std::string DeviceIdentity::Local() { return FromComponents("11111111-2222-4333-8444-555555555555", "66666666-7777-4888-9999-aaaaaaaaaaaa"); }')
$testSource = Join-Path $root 'build\PeerDeviceIdentity.cpp'
[IO.File]::WriteAllText($testSource, $identity, [Text.UTF8Encoding]::new($false))
$output = Join-Path $root 'build\image-peer'
[IO.Directory]::CreateDirectory($output) | Out-Null
$vswhere = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio\Installer\vswhere.exe'
$installation = & $vswhere -latest -products '*' -property installationPath
$msbuild = Join-Path $installation 'MSBuild\Current\Bin\MSBuild.exe'
& $msbuild "$root\core\LanTrans.Engine.vcxproj" /nologo /v:minimal /m /p:Configuration=Release /p:Platform=x64 "/p:DeviceIdentitySource=$testSource" "/p:OutDir=$output\" /p:TargetName=LanTrans.Peer "/p:ForceImportBeforeCppTargets=$root\build\LanTrans.targets"
if ($LASTEXITCODE) { throw 'Peer fixture build failed.' }
$env:LANTRANS_PEER_ENGINE_PATH = Join-Path $output 'LanTrans.Peer.dll'
try { python "$PSScriptRoot\image_pair.py"; if ($LASTEXITCODE) { throw 'Actual paired-engine image transfer failed.' } }
finally { Remove-Item Env:\LANTRANS_PEER_ENGINE_PATH -ErrorAction SilentlyContinue }
$resources = & "$root\build\resources.ps1" -EnginePath "$output\LanTrans.Peer.dll"
$framework = Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319'
$references = @('System.dll','System.Core.dll','System.Xml.dll','System.Xml.Linq.dll','System.Windows.Forms.dll','System.Drawing.dll','WPF\WindowsBase.dll','WPF\PresentationCore.dll','WPF\PresentationFramework.dll','System.Xaml.dll') | ForEach-Object { '/reference:' + (Join-Path $framework $_) }
$sources = @(Get-ChildItem -LiteralPath "$root\app" -Filter '*.cs' | Select-Object -ExpandProperty FullName)
& "$framework\csc.exe" /nologo /target:winexe /platform:x64 /main:ImagePeerHost "/out:$output\ImagePeerHost.exe" @references @resources @sources "$root\distribution\UpdateContract.cs" "$root\build\ProductVersion.cs" "$PSScriptRoot\ImagePeerHost.cs"
if ($LASTEXITCODE) { throw 'Actual WPF receiver fixture compilation failed.' }
python "$PSScriptRoot\image_ui_pair.py"
if ($LASTEXITCODE) { throw 'Actual WPF receiver image flow failed.' }
