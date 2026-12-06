param([Parameter(Mandatory=$true)][string]$SourceDirectory)
$ErrorActionPreference='Stop'
$root=[IO.Path]::GetFullPath($SourceDirectory)
$version=[IO.File]::ReadAllText((Join-Path $root 'VERSION.txt')).Trim()
$resources=& (Join-Path $root 'build\resources.ps1')
$framework=Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319'
$refs=@('System.dll','System.Core.dll','System.Xml.dll','System.Xml.Linq.dll','System.Windows.Forms.dll','System.Drawing.dll','WPF\WindowsBase.dll','WPF\PresentationCore.dll','WPF\PresentationFramework.dll','System.Xaml.dll')|ForEach-Object{'/reference:'+(Join-Path $framework $_)}
$refs+=Join-Path $root 'build\ProductVersion.cs'
$sources=@(Get-ChildItem (Join-Path $root 'app') -Filter '*.cs'|Select-Object -ExpandProperty FullName)
$output=Join-Path (Split-Path $root) ("LanTrans-$version-preview.exe")
& (Join-Path $framework 'csc.exe') /nologo /target:winexe /main:DpiPreview /platform:x64 /optimize+ /utf8output @resources "/win32manifest:$root\app\app.manifest" "/win32icon:$root\build\LanTrans.ico" "/out:$output" @refs @sources (Join-Path $root 'distribution\UpdateContract.cs') (Join-Path $root 'tests\DpiPreview.cs')
if($LASTEXITCODE){throw 'UI probe compilation failed'}
