param([switch]$Baseline)
$ErrorActionPreference='Stop'
$root=Split-Path $PSScriptRoot
$directory=Join-Path $root ('build\socket-inheritance-'+[Guid]::NewGuid().ToString('N').Substring(0,8))
[IO.Directory]::CreateDirectory($directory) | Out-Null
Copy-Item -LiteralPath "$root\build\native\LanTrans.Engine.dll" -Destination "$directory\LanTrans.Engine.dll"
$compiler=Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
& $compiler /nologo /target:exe /platform:x64 /reference:System.Xml.Linq.dll "/out:$directory\SocketInheritanceTests.exe" "$PSScriptRoot\SocketInheritanceTests.cs" "$root\distribution\UpdateContract.cs"
if($LASTEXITCODE){throw 'Socket inheritance test compilation failed'}
$testArguments=@();if($Baseline){$testArguments+='--expect-inherited'}
& "$directory\SocketInheritanceTests.exe" @testArguments
if($LASTEXITCODE){throw 'Socket inheritance test failed'}
