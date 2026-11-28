$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot
& (Join-Path $PSScriptRoot 'version.ps1')
$version = [IO.File]::ReadAllText((Join-Path $root 'VERSION.txt')).Trim()
& (Join-Path $PSScriptRoot 'icon.ps1') -OutputPath (Join-Path $PSScriptRoot 'LanTrans.ico')
$source = Join-Path $root 'upstream\ipmsg-master\src\ipmsg.rc'
$resource = [IO.File]::ReadAllText($source)
$iconPath = (Join-Path $PSScriptRoot 'LanTrans.ico').Replace('\', '/')
$resource = [regex]::Replace($resource, '(?m)^(\w+\s+ICON\s+)"[^"]+"', ('${1}"' + $iconPath + '"'))
foreach ($entry in @{
    Comments = 'LanTrans LAN messaging and file transfer engine'
    CompanyName = 'LanTrans'
    FileDescription = 'LanTrans Engine'
    InternalName = 'LanTrans.Engine'
    OriginalFilename = 'LanTrans.Engine.dll'
    ProductName = 'LanTrans'
    FileVersion = "$version.0"
    ProductVersion = $version
}.GetEnumerator()) {
    $resource = [regex]::Replace($resource, ('VALUE "' + $entry.Key + '", "[^"]*"'), ('VALUE "' + $entry.Key + '", "' + $entry.Value + '"'))
}
$resource = $resource.Replace('FILETYPE 0x1L', 'FILETYPE 0x2L')
$numeric = $version.Replace('.', ',') + ',0'
$resource = [regex]::Replace($resource, '(?m)^(\s*(?:FILEVERSION|PRODUCTVERSION))\s+[0-9,]+', ('${1} ' + $numeric))
$resource = [regex]::Replace($resource, '(?m)^(\s*IDS_IPMSG\s+)"[^"]*"', '${1}"LanTrans"')
$resource = [regex]::Replace($resource, '(?m)^(\s*IDS_CAPTION\s+)"[^"]*"', '${1}"LanTrans (member:%d)"')
[IO.File]::WriteAllText((Join-Path $PSScriptRoot 'LanTrans.Engine.rc'), ("#pragma code_page(65001)`r`n" + $resource), [Text.UTF8Encoding]::new($false))
