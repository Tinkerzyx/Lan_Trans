param([string]$AppDirectory, [string]$Executable)
$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
if (!$Executable) {
    $version = [IO.File]::ReadAllText((Join-Path $root 'VERSION.txt')).Trim()
    $Executable = if ($AppDirectory) { Join-Path $AppDirectory "LanTrans-$version.exe" } else { Join-Path $root "dist\LanTrans-$version.exe" }
}
if (!(Test-Path -LiteralPath $executable)) { throw 'Build LanTrans.exe first.' }
$assembly = [Reflection.Assembly]::Load([IO.File]::ReadAllBytes($executable))
foreach ($name in @('LanTrans.Engine.dll.gz', 'LanTrans.MainWindow.xaml', 'LanTrans.Documents.IPMSG-LICENSE.txt', 'LanTrans.Documents.THIRD-PARTY-NOTICES.txt')) {
    if ($assembly.GetManifestResourceNames() -notcontains $name) { throw "Missing embedded resource: $name" }
}
Get-Item -LiteralPath $executable | Select-Object FullName,Length
Get-FileHash -LiteralPath $executable -Algorithm SHA256 | Select-Object Algorithm,Hash
