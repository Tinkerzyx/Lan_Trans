$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Xml.Linq
$root = Split-Path $PSScriptRoot
$environment = 'glados-check-in-d0fljfnded272ad4'
$origin = 'https://glados-check-in-d0fljfnded272ad4-1441954144.tcloudbaseapp.com'
$version = [IO.File]::ReadAllText((Join-Path $root 'VERSION.txt')).Trim()
$staging = Join-Path $root 'build\lan_publish'
[IO.Directory]::CreateDirectory($staging) | Out-Null
[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
$manifestPath = Join-Path $root 'build\release.xml'
$manifest = [Xml.Linq.XElement]::Load($manifestPath)
$payload = Join-Path $root "dist\LanTrans-$version.exe"
$installer = Join-Path $root "dist\LanTrans-Setup-$version.exe"
$hash = (Get-FileHash -LiteralPath $payload).Hash.ToLowerInvariant()
$length = (Get-Item -LiteralPath $payload).Length
$url = "$origin/lan_trans/updates/releases/lan_LanTrans-$version.exe"
if ($manifest.Name.LocalName -ne 'lan_release' -or [string]$manifest.Attribute('version').Value -ne $version -or $manifest.Attribute('url').Value -ne $url -or $manifest.Attribute('sha256').Value -ne $hash -or [long]$manifest.Attribute('length').Value -ne $length) { throw 'Manifest does not match this release. Rebuild installer first.' }
$rsa = [Security.Cryptography.RSACryptoServiceProvider]::new(); $rsa.PersistKeyInCsp = $false
try {
    $rsa.FromXmlString([IO.File]::ReadAllText((Join-Path $root 'assets\update-public-key.xml')))
    $data = "LanTrans/update/v1`n$version`n$url`n$length`n$hash"
    if (!$rsa.VerifyData([Text.Encoding]::UTF8.GetBytes($data), [Security.Cryptography.CryptoConfig]::MapNameToOID('SHA256'), [Convert]::FromBase64String($manifest.Attribute('signature').Value))) { throw 'Release signature invalid.' }
} finally { $rsa.Dispose() }
foreach ($file in @($payload, $installer)) {
    if ([Diagnostics.FileVersionInfo]::GetVersionInfo($file).ProductVersion -ne $version) { throw "Wrong version: $file" }
    if ((Get-Item -LiteralPath $file).Length -gt 50MB) { throw "Hosting file too large: $file" }
}
function Read-Remote([string]$path, [switch]$AllowMissing) {
    $request = [Net.HttpWebRequest]::Create("$origin/$path" + '?verify=' + [DateTime]::UtcNow.Ticks)
    $request.Timeout = 30000; $request.ReadWriteTimeout = 30000; $request.AllowAutoRedirect = $false
    try { $response = $request.GetResponse() } catch [Net.WebException] {
        if ($AllowMissing -and $_.Exception.Response -and [int]$_.Exception.Response.StatusCode -eq 404) { $_.Exception.Response.Dispose(); return $null }
        throw
    }
    try {
        $stream = $response.GetResponseStream(); $memory = [IO.MemoryStream]::new()
        try { $stream.CopyTo($memory); return ,$memory.ToArray() } finally { $memory.Dispose(); $stream.Dispose() }
    } finally { $response.Dispose() }
}
function Digest([byte[]]$bytes) { $sha = [Security.Cryptography.SHA256]::Create(); try { [BitConverter]::ToString($sha.ComputeHash($bytes)).Replace('-','').ToLowerInvariant() } finally { $sha.Dispose() } }
function Publish([string]$source, [string]$directory, [string]$name, [switch]$Mutable) {
    $remote = "$directory/$name"
    $localHash = (Get-FileHash -LiteralPath $source).Hash.ToLowerInvariant()
    $existing = Read-Remote $remote -AllowMissing
    if ($null -ne $existing -and (Digest $existing) -eq $localHash) { Write-Host "Already verified: $remote"; return }
    if (!$Mutable -and $null -ne $existing) { throw "Immutable release already exists with different content: $remote. Bump version before publishing." }
    $localDirectory = Join-Path $staging ($name -replace '\.', '_')
    [IO.Directory]::CreateDirectory($localDirectory) | Out-Null
    Copy-Item -LiteralPath $source -Destination (Join-Path $localDirectory $name) -Force
    & tcb hosting deploy $localDirectory $directory -e $environment --verify --json
    if ($LASTEXITCODE) { throw "Upload failed: $remote" }
    $downloaded = Read-Remote $remote
    if ((Digest $downloaded) -ne $localHash) { throw "Public HTTPS verification failed: $remote" }
    Write-Host "Published and verified: $origin/$remote"
}
$previous = Read-Remote 'lan_trans/updates/lan_latest.xml' -AllowMissing
if ($null -ne $previous) {
    $old = [Xml.Linq.XElement]::Parse([Text.Encoding]::UTF8.GetString($previous).TrimStart([char]0xFEFF))
    if ([version]$old.Attribute('version').Value -gt [version]$version) { throw 'Refusing to roll the public feed back to an older version.' }
    if ($old.Attribute('version').Value -eq $version -and $old.Attribute('sha256').Value -ne $hash) { throw 'This version has already been published with different content.' }
}
# Publish both binaries and verify their public downloads before moving the update pointer.
Publish $payload 'lan_trans/updates/releases' "lan_LanTrans-$version.exe"
Publish $installer 'lan_trans/updates/installers' "lan_LanTrans-Setup-$version.exe"
Publish $manifestPath 'lan_trans/updates' 'lan_latest.xml' -Mutable
