$ErrorActionPreference='Stop'
$root=Split-Path $PSScriptRoot
$output=Join-Path $root ('build\network-repair-'+[Guid]::NewGuid().ToString('N').Substring(0,8))
[IO.Directory]::CreateDirectory($output)|Out-Null
$compiler=Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
& $compiler /nologo /target:exe /platform:x64 "/out:$output\NetworkRepairTests.exe" "$root\app\LanNetwork.cs" "$PSScriptRoot\NetworkRepairTests.cs"
if($LASTEXITCODE){throw 'Network repair test compilation failed'}
& "$output\NetworkRepairTests.exe"
if($LASTEXITCODE){throw 'Network repair test failed'}
