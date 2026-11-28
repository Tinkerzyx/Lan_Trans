$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.Xml.Linq
$root=Split-Path $PSScriptRoot
$environment='glados-check-in-d0fljfnded272ad4'
$origin='https://glados-check-in-d0fljfnded272ad4-1441954144.tcloudbaseapp.com'
$version=[IO.File]::ReadAllText("$root\VERSION.txt").Trim()
$payload=Join-Path $root "dist\LanTrans-Win7-$version.exe"
$installer=Join-Path $root "dist\LanTrans-Win7-Setup-$version.exe"
$manifestPath=Join-Path $root 'build\win7\release.xml'
$manifest=[Xml.Linq.XElement]::Load($manifestPath)
$hash=(Get-FileHash -LiteralPath $payload).Hash.ToLowerInvariant(); $length=(Get-Item -LiteralPath $payload).Length
$url="$origin/lan_trans/updates/releases/lan_LanTrans-Win7-$version.exe"
if($manifest.Name.LocalName -ne 'lan_release' -or $manifest.Attribute('product').Value -ne 'LanTransWin7' -or $manifest.Attribute('version').Value -ne $version -or $manifest.Attribute('url').Value -ne $url -or $manifest.Attribute('sha256').Value -ne $hash -or [long]$manifest.Attribute('length').Value -ne $length){throw 'Win7 manifest does not match current binaries.'}
$rsa=[Security.Cryptography.RSACryptoServiceProvider]::new(); $rsa.PersistKeyInCsp=$false
try { $rsa.FromXmlString([IO.File]::ReadAllText("$root\assets\update-public-key.xml")); $canonical="LanTrans/win7/update/v1`n$version`n$url`n$length`n$hash"; if(!$rsa.VerifyData([Text.Encoding]::UTF8.GetBytes($canonical),[Security.Cryptography.CryptoConfig]::MapNameToOID('SHA256'),[Convert]::FromBase64String($manifest.Attribute('signature').Value))){throw 'Win7 release signature invalid.'} } finally { $rsa.Dispose() }
foreach($file in @($payload,$installer)){ if((Get-Item -LiteralPath $file).Length -gt 50MB -or [Diagnostics.FileVersionInfo]::GetVersionInfo($file).ProductVersion -ne $version){throw "Invalid release binary: $file"} }
[Net.ServicePointManager]::SecurityProtocol=[Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
function Remote([string]$path,[switch]$Missing) {
    $request=[Net.HttpWebRequest]::Create("$origin/$path"+'?verify='+[DateTime]::UtcNow.Ticks); $request.Timeout=30000; $request.ReadWriteTimeout=30000; $request.AllowAutoRedirect=$false
    try{$response=$request.GetResponse()} catch [Net.WebException] {if($Missing -and $_.Exception.Response -and [int]$_.Exception.Response.StatusCode -eq 404){$_.Exception.Response.Dispose();return $null};throw}
    try{$stream=$response.GetResponseStream();$memory=[IO.MemoryStream]::new();try{$stream.CopyTo($memory);return ,$memory.ToArray()}finally{$memory.Dispose();$stream.Dispose()}}finally{$response.Dispose()}
}
function Digest([byte[]]$bytes){$sha=[Security.Cryptography.SHA256]::Create();try{[BitConverter]::ToString($sha.ComputeHash($bytes)).Replace('-','').ToLowerInvariant()}finally{$sha.Dispose()}}
function Upload([string]$source,[string]$directory,[string]$name,[switch]$Mutable) {
    $remote="$directory/$name"; $expected=(Get-FileHash -LiteralPath $source).Hash.ToLowerInvariant(); $old=Remote $remote -Missing
    if($null -ne $old -and (Digest $old) -eq $expected){Write-Host "Already verified: $remote";return}
    if(!$Mutable -and $null -ne $old){throw "Immutable Win7 release already exists with different bytes: $remote"}
    $staging=Join-Path $root ('build\lan_publish\win7_'+($name -replace '\.','_')); [IO.Directory]::CreateDirectory($staging) | Out-Null
    Copy-Item -LiteralPath $source -Destination (Join-Path $staging $name) -Force
    & tcb hosting deploy $staging $directory -e $environment --verify --json
    if($LASTEXITCODE){throw "Upload failed: $remote"}
    if((Digest (Remote $remote)) -ne $expected){throw "Public download mismatch: $remote"}
    Write-Host "Published and verified: $origin/$remote"
}
$oldFeed=Remote 'lan_trans/updates/lan_win7_latest.xml' -Missing
if($null -ne $oldFeed){$old=[Xml.Linq.XElement]::Parse([Text.Encoding]::UTF8.GetString($oldFeed).TrimStart([char]0xFEFF)); if([version]$old.Attribute('version').Value -gt [version]$version){throw 'Refusing to downgrade Win7 feed.'}; if($old.Attribute('version').Value -eq $version -and $old.Attribute('sha256').Value -ne $hash){throw 'Win7 version already published with different bytes.'}}
Upload $payload 'lan_trans/updates/releases' "lan_LanTrans-Win7-$version.exe"
Upload $installer 'lan_trans/updates/installers' "lan_LanTrans-Win7-Setup-$version.exe"
Upload $manifestPath 'lan_trans/updates' 'lan_win7_latest.xml' -Mutable
