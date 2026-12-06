$ErrorActionPreference='Stop'
$root=Split-Path $PSScriptRoot
$directory=Join-Path $root 'build\attachment-type-tests'
[IO.Directory]::CreateDirectory($directory)|Out-Null
$compiler=Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
& $compiler /nologo /target:exe /platform:x64 /utf8output /codepage:65001 "/out:$directory\AttachmentTypeTests.exe" /reference:System.Xml.Linq.dll /reference:System.Xml.dll /reference:System.Core.dll (Join-Path $root 'app\AttachmentState.cs') (Join-Path $PSScriptRoot 'AttachmentTypeTests.cs')
if($LASTEXITCODE){throw 'Attachment type test compilation failed'}
& "$directory\AttachmentTypeTests.exe"
if($LASTEXITCODE){throw 'Attachment type tests failed'}
