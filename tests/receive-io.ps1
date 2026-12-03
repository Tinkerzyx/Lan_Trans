param([string]$Python='python')
$ErrorActionPreference='Stop'
$root=Split-Path $PSScriptRoot
$vswhere=Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio\Installer\vswhere.exe'
$msbuild=& $vswhere -latest -products '*' -find 'MSBuild\**\Bin\MSBuild.exe'|Select-Object -First 1
$sdk=& "$root\build\windows-sdk.ps1"
$output=Join-Path $root 'build\receive-io-test'
& $msbuild "$PSScriptRoot\receive-io.vcxproj" /nologo /v:minimal /m /p:Configuration=Release /p:Platform=x64 "/p:WindowsTargetPlatformVersion=$sdk"
if($LASTEXITCODE){throw 'Receive IO unit build failed'}
& "$output\ReceiveIoTests.exe"
if($LASTEXITCODE){throw 'Receive IO unit regression failed'}
# Only this isolated DLL compiles the finite synthetic pause. Production identity
# and production engine build properties are unchanged.
& $msbuild "$root\core\LanTrans.Engine.vcxproj" /nologo /v:minimal /m /p:Configuration=Release /p:Platform=x64 /p:ReceiveIoTest=true "/p:OutDir=$output\" "/p:IntDir=$output\obj\" /p:TargetName=LanTrans.ReceiveIoTest "/p:WindowsTargetPlatformVersion=$sdk" "/p:ForceImportBeforeCppTargets=$root\build\LanTrans.targets"
if($LASTEXITCODE){throw 'Receive IO isolated engine build failed'}
$previous=$env:LANTRANS_ENGINE_PATH
try {
 $env:LANTRANS_ENGINE_PATH="$output\LanTrans.ReceiveIoTest.dll"
 foreach($case in @('normal','write','flush','network','metadata','dense','cancel','truncate')){
  & $Python "$PSScriptRoot\receive_io.py" $case
  if($LASTEXITCODE){throw "Receive IO encrypted regression failed: $case"}
 }
} finally {$env:LANTRANS_ENGINE_PATH=$previous}
