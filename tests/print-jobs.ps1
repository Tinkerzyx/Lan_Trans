$ErrorActionPreference='Stop'
$root=Split-Path $PSScriptRoot
$directory=Join-Path $root ('build\printing\jobs-check-'+[Guid]::NewGuid().ToString('N').Substring(0,8))
[IO.Directory]::CreateDirectory($directory) | Out-Null
$framework=Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319'
$references=@('System.dll','System.Core.dll','System.Xml.dll','System.Xml.Linq.dll','System.Windows.Forms.dll','System.Drawing.dll','WPF\WindowsBase.dll','WPF\PresentationCore.dll','WPF\PresentationFramework.dll','System.Xaml.dll') | ForEach-Object { '/reference:'+(Join-Path $framework $_) }
$sources=@(Get-ChildItem -LiteralPath "$root\app" -Filter '*.cs' | Select-Object -ExpandProperty FullName)
& "$framework\csc.exe" /nologo /utf8output /debug:full /target:exe /platform:x64 /main:PrintJobsTests "/out:$directory\PrintJobsTests.exe" @references @sources "$root\distribution\UpdateContract.cs" "$root\build\ProductVersion.cs" "$root\tests\PrintJobsTests.cs"
if($LASTEXITCODE){throw 'Print workflow test compilation failed'}
& "$directory\PrintJobsTests.exe" $directory
if($LASTEXITCODE){throw 'Print workflow regression failed'}
