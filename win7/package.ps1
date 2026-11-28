$ErrorActionPreference='Stop'
$root=Split-Path $PSScriptRoot
$version=[IO.File]::ReadAllText("$root\VERSION.txt").Trim()
$items=@(@('LanTrans-Win7.exe',"LanTrans-Win7-$version.exe"),@('LanTrans-Win7-Setup.exe',"LanTrans-Win7-Setup-$version.exe"))
foreach($entry in $items) {
    $source=Join-Path $root "build\win7\$($entry[0])"; $target=Join-Path $root "dist\$($entry[1])"
    if([Diagnostics.FileVersionInfo]::GetVersionInfo($source).ProductVersion -ne $version){throw "Win7 build version mismatch: $source"}
    Copy-Item -LiteralPath $source -Destination $target -Force
    Get-Item -LiteralPath $target | Select-Object FullName,Length
}
