param([switch]$Initialize, [string]$Executable)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot
$keyDirectory = Join-Path $env:LOCALAPPDATA 'LanTransPublisher'
$keyFile = Join-Path $keyDirectory 'release-key.dpapi'
$publicFile = Join-Path $root 'assets\update-public-key.xml'
Add-Type -AssemblyName System.Security
Add-Type -AssemblyName System.Xml.Linq
if (!(Test-Path -LiteralPath $keyFile)) {
    if (!$Initialize -or (Test-Path -LiteralPath $publicFile)) { throw 'Publisher private key unavailable. Restore the original DPAPI signing key; never silently rotate the trusted key.' }
    [IO.Directory]::CreateDirectory($keyDirectory) | Out-Null
    $rsa = [Security.Cryptography.RSACryptoServiceProvider]::new(2048)
    $rsa.PersistKeyInCsp = $false
    try {
        $encrypted = [Security.Cryptography.ProtectedData]::Protect([Text.Encoding]::UTF8.GetBytes($rsa.ToXmlString($true)), $null, [Security.Cryptography.DataProtectionScope]::CurrentUser)
        [IO.File]::WriteAllBytes($keyFile, $encrypted)
        [IO.File]::WriteAllText($publicFile, $rsa.ToXmlString($false), [Text.UTF8Encoding]::new($false))
    } finally { $rsa.Dispose() }
}
if ($Initialize) { Write-Host 'Publisher key initialized outside workspace; only public key enters the app.'; return }
$version = [IO.File]::ReadAllText((Join-Path $root 'VERSION.txt')).Trim()
if (!$Executable) { $Executable = Join-Path $root "dist\LanTrans-$version.exe" }
$hash = (Get-FileHash -LiteralPath $Executable).Hash.ToLowerInvariant()
$length = (Get-Item -LiteralPath $Executable).Length
$url = "https://glados-check-in-d0fljfnded272ad4-1441954144.tcloudbaseapp.com/lan_trans/updates/releases/lan_LanTrans-$version.exe"
$data = "LanTrans/update/v1`n$version`n$url`n$length`n$hash"
$rsa = [Security.Cryptography.RSACryptoServiceProvider]::new()
$rsa.PersistKeyInCsp = $false
try {
    $private = [Security.Cryptography.ProtectedData]::Unprotect([IO.File]::ReadAllBytes($keyFile), $null, [Security.Cryptography.DataProtectionScope]::CurrentUser)
    $rsa.FromXmlString([Text.Encoding]::UTF8.GetString($private))
    if ($rsa.ToXmlString($false) -ne [IO.File]::ReadAllText($publicFile)) { throw 'Signing key does not match trusted public key.' }
    $signature = [Convert]::ToBase64String($rsa.SignData([Text.Encoding]::UTF8.GetBytes($data), [Security.Cryptography.CryptoConfig]::MapNameToOID('SHA256')))
} finally { $rsa.Dispose(); if ($private) { [Array]::Clear($private, 0, $private.Length) } }
$xml = [Xml.Linq.XElement]::new('lan_release', [Xml.Linq.XAttribute]::new('product','LanTrans'), [Xml.Linq.XAttribute]::new('version',$version), [Xml.Linq.XAttribute]::new('url',$url), [Xml.Linq.XAttribute]::new('length',[string]$length), [Xml.Linq.XAttribute]::new('sha256',$hash), [Xml.Linq.XAttribute]::new('signature',$signature))
$xml.Save((Join-Path $root 'build\release.xml'))
Write-Host "Signed release: $version"
