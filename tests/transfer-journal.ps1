param()
$ErrorActionPreference='Stop'
$root=Split-Path $PSScriptRoot
$output=Join-Path $root ('build\transfer-journal-test\'+[Guid]::NewGuid().ToString('N'))
[IO.Directory]::CreateDirectory($output)|Out-Null
$framework=Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319'
& "$framework\csc.exe" /nologo /target:exe /platform:x64 /reference:System.Core.dll /reference:System.Xml.dll /reference:System.Xml.Linq.dll "/out:$output\JournalTests.exe" "$root\app\TransferJournal.cs" "$PSScriptRoot\TransferJournalTests.cs"
if($LASTEXITCODE){throw 'Journal test compile failed'}
& "$output\JournalTests.exe" $output
if($LASTEXITCODE){throw 'Journal regression failed'}
