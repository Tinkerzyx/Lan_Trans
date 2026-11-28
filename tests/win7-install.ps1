$ErrorActionPreference = 'Stop'
$root=Split-Path $PSScriptRoot
$directory=Join-Path $root ('build\win7-install-check-'+[Guid]::NewGuid().ToString('N').Substring(0,8))
foreach($name in @('install','desktop','menu')) { [IO.Directory]::CreateDirectory((Join-Path $directory $name)) | Out-Null }
$vswhere=Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio\Installer\vswhere.exe'; $installation=& $vswhere -latest -products '*' -property installationPath
$msbuild=Join-Path $installation 'MSBuild\Current\Bin\MSBuild.exe'; $sdk=Get-ChildItem "${env:ProgramFiles(x86)}\Windows Kits\10\Lib" -Directory | Sort-Object Name -Descending | Select-Object -First 1 -ExpandProperty Name
& $msbuild "$root\win7\install-tests.vcxproj" /nologo /v:minimal /p:Configuration=Release /p:Platform=x64 "/p:WindowsTargetPlatformVersion=$sdk"
if($LASTEXITCODE){throw 'Native install test build failed.'}
$env:LANTRANS_WIN7_TEST_INSTALL_ROOT=Join-Path $directory 'install'; $env:LANTRANS_WIN7_TEST_DESKTOP=Join-Path $directory 'desktop'; $env:LANTRANS_WIN7_TEST_MENU=Join-Path $directory 'menu'
try {
    & "$root\build\win7-test\Win7InstallTests.exe" "$root\build\win7\LanTrans-Win7.exe"
    if($LASTEXITCODE){throw 'Native installer test failed.'}
    $key=Get-ItemProperty 'HKCU:\Software\LanTransTests\Win7Uninstall'; if($key.InstallLocation -ne $env:LANTRANS_WIN7_TEST_INSTALL_ROOT){throw 'Wrong isolated uninstall registry location.'}
} finally {
    Remove-Item Env:\LANTRANS_WIN7_TEST_INSTALL_ROOT,Env:\LANTRANS_WIN7_TEST_DESKTOP,Env:\LANTRANS_WIN7_TEST_MENU -ErrorAction SilentlyContinue
    Remove-Item -LiteralPath 'HKCU:\Software\LanTransTests\Win7Uninstall' -Force -ErrorAction SilentlyContinue
    Remove-Item -LiteralPath 'HKCU:\Software\LanTransTests\Win7Run' -Force -ErrorAction SilentlyContinue
}
