$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Xml.Linq
$root = Split-Path $PSScriptRoot
$directory = Join-Path $root ('build\win7-update-check-' + [Guid]::NewGuid().ToString('N').Substring(0,8)); [IO.Directory]::CreateDirectory($directory) | Out-Null
$version = [IO.File]::ReadAllText("$root\VERSION.txt").Trim(); $app = Join-Path $root 'build\win7\LanTrans-Win7.exe'
$hash = (Get-FileHash -LiteralPath $app).Hash.ToLowerInvariant(); $length = (Get-Item -LiteralPath $app).Length
$url = "https://glados-check-in-d0fljfnded272ad4-1441954144.tcloudbaseapp.com/lan_trans/updates/releases/lan_LanTrans-Win7-$version.exe"
$canonical = "LanTrans/win7/update/v1`n$version`n$url`n$length`n$hash"
$rsa = [Security.Cryptography.RSACryptoServiceProvider]::new(2048); $rsa.PersistKeyInCsp=$false
try {
    [IO.File]::WriteAllBytes("$directory\public.bin",$rsa.ExportCspBlob($false))
    $signature=[Convert]::ToBase64String($rsa.SignData([Text.Encoding]::UTF8.GetBytes($canonical),[Security.Cryptography.CryptoConfig]::MapNameToOID('SHA256')))
} finally { $rsa.Dispose() }
$xml=[Xml.Linq.XElement]::new('lan_release',[Xml.Linq.XAttribute]::new('product','LanTransWin7'),[Xml.Linq.XAttribute]::new('version',$version),[Xml.Linq.XAttribute]::new('url',$url),[Xml.Linq.XAttribute]::new('length',[string]$length),[Xml.Linq.XAttribute]::new('sha256',$hash),[Xml.Linq.XAttribute]::new('signature',$signature)); $xml.Save("$directory\release.xml")
$vswhere = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio\Installer\vswhere.exe'; $installation = & $vswhere -latest -products '*' -property installationPath
$msbuild=Join-Path $installation 'MSBuild\Current\Bin\MSBuild.exe'; $sdk=Get-ChildItem "${env:ProgramFiles(x86)}\Windows Kits\10\Lib" -Directory | Sort-Object Name -Descending | Select-Object -First 1 -ExpandProperty Name
& $msbuild "$root\win7\update-tests.vcxproj" /nologo /v:minimal /p:Configuration=Release /p:Platform=x64 "/p:WindowsTargetPlatformVersion=$sdk"
if($LASTEXITCODE){throw 'Native update tests failed to build.'}
& "$root\build\win7-test\Win7UpdateTests.exe" "$directory\public.bin" "$directory\release.xml" $app
if($LASTEXITCODE){throw 'Native update contract tests failed.'}
