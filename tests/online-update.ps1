$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot
$directory = Join-Path $root ('build\online-check-' + [Guid]::NewGuid().ToString('N').Substring(0,8))
[IO.Directory]::CreateDirectory($directory) | Out-Null
$framework = Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319'
$references = @('System.dll','System.Core.dll','System.Xml.dll','System.Xml.Linq.dll') | ForEach-Object { '/reference:' + (Join-Path $framework $_) }
& "$framework\csc.exe" /nologo /target:exe /platform:x64 "/out:$directory\OnlineUpdateProbe.exe" @references "/resource:$root\assets\update-public-key.xml,LanTrans.UpdatePublicKey.xml" "$root\distribution\UpdateContract.cs" "$PSScriptRoot\OnlineUpdateProbe.cs"
if ($LASTEXITCODE) { throw 'Online update test compilation failed.' }
& "$directory\OnlineUpdateProbe.exe" "$directory\download" ([IO.File]::ReadAllText("$root\VERSION.txt").Trim())
if ($LASTEXITCODE) { throw 'Online update test failed.' }
