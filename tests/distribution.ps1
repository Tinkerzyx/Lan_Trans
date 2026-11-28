$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Xml.Linq
$root = Split-Path $PSScriptRoot
$directory = Join-Path $root ('build\distribution-check-' + [Guid]::NewGuid().ToString('N').Substring(0,8))
[IO.Directory]::CreateDirectory($directory) | Out-Null
$framework = Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319'
$compiler = Join-Path $framework 'csc.exe'
$references = @('System.dll','System.Core.dll','System.Xml.dll','System.Xml.Linq.dll','System.Windows.Forms.dll','System.Drawing.dll') | ForEach-Object { '/reference:' + (Join-Path $framework $_) }
foreach ($entry in @{ 'old.exe'='OLD'; 'next.exe'='NEW'; 'failed.exe'='FAIL_HEALTH' }.GetEnumerator()) {
    & $compiler /nologo /target:exe /platform:x64 "/define:$($entry.Value)" "/out:$directory\$($entry.Key)" @references "$PSScriptRoot\UpdateFixture.cs" "$root\distribution\UpdateContract.cs"
    if ($LASTEXITCODE) { throw 'Update fixture build failed.' }
}
$rsa = [Security.Cryptography.RSACryptoServiceProvider]::new(2048); $rsa.PersistKeyInCsp = $false
try { [IO.File]::WriteAllText("$directory\private.xml", $rsa.ToXmlString($true)); [IO.File]::WriteAllText("$directory\public.xml", $rsa.ToXmlString($false)) } finally { $rsa.Dispose() }
$payload = Join-Path $directory 'old.exe'; $hash = (Get-FileHash $payload).Hash.ToLowerInvariant(); $length = (Get-Item $payload).Length
$url = 'https://glados-check-in-d0fljfnded272ad4-1441954144.tcloudbaseapp.com/lan_trans/updates/releases/lan_LanTrans-0.1.8.exe'
$data = "LanTrans/update/v1`n0.1.8`n$url`n$length`n$hash"
$rsa = [Security.Cryptography.RSACryptoServiceProvider]::new(); $rsa.PersistKeyInCsp = $false
try { $rsa.FromXmlString([IO.File]::ReadAllText("$directory\private.xml")); $signature = [Convert]::ToBase64String($rsa.SignData([Text.Encoding]::UTF8.GetBytes($data),[Security.Cryptography.CryptoConfig]::MapNameToOID('SHA256'))) } finally { $rsa.Dispose() }
$manifest = [Xml.Linq.XElement]::new('lan_release', [Xml.Linq.XAttribute]::new('product','LanTrans'), [Xml.Linq.XAttribute]::new('version','0.1.8'), [Xml.Linq.XAttribute]::new('url',$url), [Xml.Linq.XAttribute]::new('length',[string]$length), [Xml.Linq.XAttribute]::new('sha256',$hash), [Xml.Linq.XAttribute]::new('signature',$signature)); $manifest.Save("$directory\release.xml")
$resources = @("/resource:$directory\public.xml,LanTrans.UpdatePublicKey.xml", "/resource:$directory\release.xml,LanTrans.Release.xml", "/resource:$payload,LanTrans.Payload.exe", "/resource:$root\build\distribution\LanTrans.exe,LanTrans.Launcher.exe", "/resource:$root\assets\LanTrans.ico,LanTrans.Icon.ico")
& $compiler /nologo /target:exe /platform:x64 /main:DistributionTests "/out:$directory\DistributionTests.exe" @references @resources "$root\distribution\UpdateContract.cs" "$root\distribution\Launcher.cs" "$root\distribution\StartupRegistration.cs" "$root\distribution\Installer.cs" "$PSScriptRoot\DistributionTests.cs"
if ($LASTEXITCODE) { throw 'Distribution test compilation failed.' }
Copy-Item -LiteralPath "$root\build\native\LanTrans.Engine.dll" -Destination "$directory\LanTrans.Engine.dll"
& "$directory\DistributionTests.exe" $directory
if ($LASTEXITCODE) { throw 'Distribution tests failed.' }
