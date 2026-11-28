$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Xml.Linq
$root = Split-Path $PSScriptRoot
$directory = Join-Path $root ('build\win7-transaction-check-' + [Guid]::NewGuid().ToString('N').Substring(0,8)); [IO.Directory]::CreateDirectory($directory) | Out-Null
$version = [IO.File]::ReadAllText("$root\VERSION.txt").Trim(); $parts=@($version.Split('.') | ForEach-Object { [int]$_ }); $number=$parts[0]*100+$parts[1]*10+$parts[2]+1
$next="$( [int][Math]::Floor($number/100) ).$([int][Math]::Floor(($number%100)/10)).$($number%10)"
$rsa=[Security.Cryptography.RSACryptoServiceProvider]::new(2048); $rsa.PersistKeyInCsp=$false
$key="$directory\public.bin"; [IO.File]::WriteAllBytes($key,$rsa.ExportCspBlob($false))
$vswhere=Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio\Installer\vswhere.exe'; $installation=& $vswhere -latest -products '*' -property installationPath
$msbuild=Join-Path $installation 'MSBuild\Current\Bin\MSBuild.exe'; $sdk=Get-ChildItem "${env:ProgramFiles(x86)}\Windows Kits\10\Lib" -Directory | Sort-Object Name -Descending | Select-Object -First 1 -ExpandProperty Name
try {
    foreach($entry in @(@('old',$version,''),@('next',$next,'WIN7_TEST_HEALTH'),@('failed',$next,''))) {
        $name=$entry[0]; $v=$entry[1].Split('.'); $define=$entry[2]; $rc="$directory\$name.rc"; $escaped=$key.Replace('\','\\')
        $source=@"
#include <windows.h>
102 RCDATA "$escaped"
1 VERSIONINFO
FILEVERSION $($v[0]),$($v[1]),$($v[2]),0
PRODUCTVERSION $($v[0]),$($v[1]),$($v[2]),0
FILEFLAGSMASK 0x3fL
FILEFLAGS 0
FILEOS 0x40004L
FILETYPE 1
BEGIN
 BLOCK "StringFileInfo"
 BEGIN
  BLOCK "040904b0"
  BEGIN
   VALUE "FileVersion", "$($entry[1]).0\0"
   VALUE "ProductVersion", "$($entry[1])\0"
  END
 END
 BLOCK "VarFileInfo"
 BEGIN
  VALUE "Translation", 0x409, 1200
 END
END
"@
        [IO.File]::WriteAllText($rc,$source,[Text.Encoding]::Unicode)
        & $msbuild "$root\win7\transaction-tests.vcxproj" /nologo /v:minimal /p:Configuration=Release /p:Platform=x64 "/p:WindowsTargetPlatformVersion=$sdk" "/p:LanTransFixtureDir=$directory" "/p:LanTransFixtureName=$name" "/p:LanTransFixtureDefine=$define" "/p:LanTransFixtureResource=$rc"
        if($LASTEXITCODE){throw "Fixture build failed: $name"}
    }
    $updates=Join-Path $directory 'updates'; [IO.Directory]::CreateDirectory($updates) | Out-Null
    $env:LANTRANS_WIN7_TEST_UPDATE_ROOT=$updates; $env:LANTRANS_WIN7_TEST_NEXT_VERSION=$next
    function New-Job([string]$fixture) {
        $job=Join-Path $updates ([Guid]::NewGuid().ToString('B')); [IO.Directory]::CreateDirectory($job) | Out-Null
        $payload=Join-Path $job 'payload.exe'; Copy-Item -LiteralPath "$directory\$fixture.exe" -Destination $payload
        $hash=(Get-FileHash -LiteralPath $payload).Hash.ToLowerInvariant(); $length=(Get-Item -LiteralPath $payload).Length
        $url="https://glados-check-in-d0fljfnded272ad4-1441954144.tcloudbaseapp.com/lan_trans/updates/releases/lan_LanTrans-Win7-$next.exe"
        $canonical="LanTrans/win7/update/v1`n$next`n$url`n$length`n$hash"
        $signature=[Convert]::ToBase64String($rsa.SignData([Text.Encoding]::UTF8.GetBytes($canonical),[Security.Cryptography.CryptoConfig]::MapNameToOID('SHA256')))
        $xml=[Xml.Linq.XElement]::new('lan_release',[Xml.Linq.XAttribute]::new('product','LanTransWin7'),[Xml.Linq.XAttribute]::new('version',$next),[Xml.Linq.XAttribute]::new('url',$url),[Xml.Linq.XAttribute]::new('length',[string]$length),[Xml.Linq.XAttribute]::new('sha256',$hash),[Xml.Linq.XAttribute]::new('signature',$signature)); $xml.Save((Join-Path $job 'release.xml'))
        return $job
    }
    function Wait-Until([scriptblock]$condition) { for($i=0;$i -lt 150;$i++){if(& $condition){return};Start-Sleep -Milliseconds 100};throw 'Timed out waiting for update transaction.' }
    foreach($mode in @('next','failed')) {
        $install=Join-Path $directory "install-$mode"; [IO.Directory]::CreateDirectory($install) | Out-Null; $env:LANTRANS_WIN7_TEST_INSTALL_ROOT=$install
        Copy-Item -LiteralPath "$directory\old.exe" -Destination "$install\LanTrans.exe"; $job=New-Job $mode
        $parent=Start-Process -FilePath "$install\LanTrans.exe" -ArgumentList '--parent', ('"'+$job+'"') -WindowStyle Hidden -Wait -PassThru
        if($parent.ExitCode){throw "Original process handshake failed: $mode"}
        if($mode -eq 'next') { Wait-Until { !(Test-Path -LiteralPath "$install\pending-update") -and (Test-Path -LiteralPath "$job\healthy") }; $expected=$next }
        else { Wait-Until { Test-Path -LiteralPath "$install\restored" }; $expected=$version }
        $actual=[Diagnostics.FileVersionInfo]::GetVersionInfo("$install\LanTrans.exe").FileVersion
        if($actual -ne "$expected.0"){throw "Wrong installed version after $mode : $actual"}
        Write-Host "PASS native update transaction: $mode"
    }
    $install=Join-Path $directory 'install-cancel'; [IO.Directory]::CreateDirectory($install) | Out-Null; $env:LANTRANS_WIN7_TEST_INSTALL_ROOT=$install
    Copy-Item -LiteralPath "$directory\old.exe" -Destination "$install\LanTrans.exe"; $job=New-Job 'next'
    $parent=Start-Process -FilePath "$install\LanTrans.exe" -ArgumentList '--cancel-parent', ('"'+$job+'"') -WindowStyle Hidden -Wait -PassThru
    if($parent.ExitCode){throw 'Cancellation handshake failed.'}
    Start-Sleep -Milliseconds 500
    if([Diagnostics.FileVersionInfo]::GetVersionInfo("$install\LanTrans.exe").FileVersion -ne "$version.0" -or (Test-Path -LiteralPath "$install\pending-update")){throw 'Cancelled update unexpectedly replaced the app.'}
    Write-Host 'PASS native update cancellation leaves installed version unchanged'
    $install=Join-Path $directory 'install-recovery'; [IO.Directory]::CreateDirectory($install) | Out-Null; $env:LANTRANS_WIN7_TEST_INSTALL_ROOT=$install; $job=New-Job 'next'
    Copy-Item -LiteralPath "$directory\next.exe" -Destination "$install\LanTrans.exe"; Copy-Item -LiteralPath "$directory\old.exe" -Destination "$job\previous.exe"; Copy-Item -LiteralPath "$directory\old.exe" -Destination "$job\updater.exe"
    [IO.File]::WriteAllBytes("$install\pending-update",[Text.Encoding]::Unicode.GetBytes($job))
    $parent=Start-Process -FilePath "$install\LanTrans.exe" -ArgumentList '--recover-parent' -WindowStyle Hidden -Wait -PassThru
    if($parent.ExitCode){throw 'Recovery parent failed.'}
    Wait-Until { Test-Path -LiteralPath "$install\restored" }
    if([Diagnostics.FileVersionInfo]::GetVersionInfo("$install\LanTrans.exe").FileVersion -ne "$version.0"){throw 'Interrupted-update recovery failed.'}
    Write-Host 'PASS native interrupted-update recovery'
} finally {
    $rsa.Dispose()
    Remove-Item Env:\LANTRANS_WIN7_TEST_UPDATE_ROOT,Env:\LANTRANS_WIN7_TEST_INSTALL_ROOT,Env:\LANTRANS_WIN7_TEST_NEXT_VERSION -ErrorAction SilentlyContinue
}
