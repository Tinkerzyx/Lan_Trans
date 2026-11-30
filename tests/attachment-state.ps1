$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot
$framework = Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319'
$compiler = Join-Path $framework 'csc.exe'
if (!(Test-Path -LiteralPath $compiler)) { throw 'Existing .NET Framework C# compiler is unavailable.' }
$output = Join-Path $root 'build\attachment-state-tests'
[IO.Directory]::CreateDirectory($output) | Out-Null
$executable = Join-Path $output 'AttachmentStateTests.exe'
& $compiler /nologo /target:exe /platform:x64 /utf8output /codepage:65001 "/out:$executable" `
    /reference:System.Xml.Linq.dll `
    (Join-Path $root 'app\AttachmentState.cs') (Join-Path $PSScriptRoot 'AttachmentStateTests.cs')
if ($LASTEXITCODE) { exit $LASTEXITCODE }
& $executable
exit $LASTEXITCODE
