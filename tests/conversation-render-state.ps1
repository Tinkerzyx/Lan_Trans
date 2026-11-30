$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot
$compiler = Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
if (!(Test-Path -LiteralPath $compiler)) { throw 'Existing .NET Framework C# compiler is unavailable.' }
$output = Join-Path $root 'build\conversation-render-state-tests'
[IO.Directory]::CreateDirectory($output) | Out-Null
$executable = Join-Path $output 'ConversationRenderStateTests.exe'
& $compiler /nologo /target:exe /platform:x64 /utf8output /codepage:65001 "/out:$executable" `
    (Join-Path $root 'app\ConversationRenderState.cs') (Join-Path $PSScriptRoot 'ConversationRenderStateTests.cs')
if ($LASTEXITCODE) { exit $LASTEXITCODE }
& $executable
exit $LASTEXITCODE
