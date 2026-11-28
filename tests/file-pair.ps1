$ErrorActionPreference='Stop'
$root=Split-Path $PSScriptRoot
& "$PSScriptRoot\build-peer.ps1"
$output=Join-Path $root ('build\file-pair-'+[Guid]::NewGuid().ToString('N').Substring(0,8))
[IO.Directory]::CreateDirectory($output)|Out-Null
$compiler=Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
& $compiler /nologo /target:exe /platform:x64 /reference:System.Xml.Linq.dll "/out:$output\FilePairTests.exe" "$PSScriptRoot\FilePairTests.cs"
if($LASTEXITCODE){throw 'File pair test compilation failed'}
& "$output\FilePairTests.exe" "$root\build\native\LanTrans.Engine.dll" "$root\build\print-peer\LanTrans.PrintPeer.dll" "$output\data"
if($LASTEXITCODE){throw 'Actual ordinary file transfer failed'}
