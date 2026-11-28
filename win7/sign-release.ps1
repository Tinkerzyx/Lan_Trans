$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.Security
Add-Type -AssemblyName System.Xml.Linq
$root=Split-Path $PSScriptRoot
$keyFile=Join-Path $env:LOCALAPPDATA 'LanTransPublisher\release-key.dpapi'
$publicFile=Join-Path $root 'assets\update-public-key.xml'
if(!(Test-Path -LiteralPath $keyFile)){throw 'Original publisher private key unavailable; do not rotate it.'}
$version=[IO.File]::ReadAllText("$root\VERSION.txt").Trim(); $app=Join-Path $root 'build\win7\LanTrans-Win7.exe'
if([Diagnostics.FileVersionInfo]::GetVersionInfo($app).ProductVersion -ne $version){throw 'Win7 executable version differs from VERSION.txt.'}
$hash=(Get-FileHash -LiteralPath $app).Hash.ToLowerInvariant(); $length=(Get-Item -LiteralPath $app).Length
$url="https://glados-check-in-d0fljfnded272ad4-1441954144.tcloudbaseapp.com/lan_trans/updates/releases/lan_LanTrans-Win7-$version.exe"
$canonical="LanTrans/win7/update/v1`n$version`n$url`n$length`n$hash"
$rsa=[Security.Cryptography.RSACryptoServiceProvider]::new(); $rsa.PersistKeyInCsp=$false
try {
    $private=[Security.Cryptography.ProtectedData]::Unprotect([IO.File]::ReadAllBytes($keyFile),$null,[Security.Cryptography.DataProtectionScope]::CurrentUser)
    $rsa.FromXmlString([Text.Encoding]::UTF8.GetString($private))
    if($rsa.ToXmlString($false) -ne [IO.File]::ReadAllText($publicFile)){throw 'Publisher key does not match the pinned public key.'}
    $signature=[Convert]::ToBase64String($rsa.SignData([Text.Encoding]::UTF8.GetBytes($canonical),[Security.Cryptography.CryptoConfig]::MapNameToOID('SHA256')))
} finally { $rsa.Dispose(); if($private){[Array]::Clear($private,0,$private.Length)} }
$xml=[Xml.Linq.XElement]::new('lan_release',[Xml.Linq.XAttribute]::new('product','LanTransWin7'),[Xml.Linq.XAttribute]::new('version',$version),[Xml.Linq.XAttribute]::new('url',$url),[Xml.Linq.XAttribute]::new('length',[string]$length),[Xml.Linq.XAttribute]::new('sha256',$hash),[Xml.Linq.XAttribute]::new('signature',$signature)); $xml.Save("$root\build\win7\release.xml")
Write-Host "Signed Win7 release: $version"
