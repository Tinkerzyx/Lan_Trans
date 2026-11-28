$ErrorActionPreference='Stop'
$root=Split-Path $PSScriptRoot
$directory=Join-Path $root ('build\printing\check-'+[Guid]::NewGuid().ToString('N').Substring(0,8))
[IO.Directory]::CreateDirectory($directory) | Out-Null
$framework=Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319'
& "$framework\csc.exe" /nologo /utf8output /target:exe /platform:x64 /reference:System.dll /reference:System.Core.dll /reference:System.Drawing.dll /reference:System.Xml.dll /reference:System.Xml.Linq.dll "/out:$directory\PhotoPrintingTests.exe" "$root\app\PhotoPrinting.cs" "$root\tests\PhotoPrintingTests.cs"
if($LASTEXITCODE){throw 'Photo printing regression compilation failed'}
& "$directory\PhotoPrintingTests.exe" $directory "$root\build\printing\l805-a4-photo.xml"
if($LASTEXITCODE){throw 'Photo printing regression failed'}
