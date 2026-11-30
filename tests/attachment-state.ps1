$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot
$framework = Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319'
$compiler = Join-Path $framework 'csc.exe'
if (!(Test-Path -LiteralPath $compiler)) { throw 'Existing .NET Framework C# compiler is unavailable.' }
$output = Join-Path $root 'build\attachment-state-tests'
[IO.Directory]::CreateDirectory($output) | Out-Null
$references = @('/reference:System.Xml.Linq.dll', '/reference:System.Xml.dll', '/reference:System.Core.dll')
$testSource = Join-Path $PSScriptRoot 'AttachmentStateTests.cs'

# This fixture retains only the old XML merge expression, not the full client.
$beforeExecutable = Join-Path $output 'AttachmentStateBefore12B.exe'
& $compiler /nologo /target:exe /platform:x64 /utf8output /codepage:65001 "/out:$beforeExecutable" @references `
    (Join-Path $PSScriptRoot 'fixtures\AttachmentStateBefore12B.cs') $testSource
if ($LASTEXITCODE) { exit $LASTEXITCODE }
$beforeOutput = @(& $beforeExecutable)
$beforeExit = $LASTEXITCODE
$beforeOutput | Write-Output
if ($beforeExit -ne 1 -or
    !($beforeOutput -match '^FAIL missing update files.*NullReferenceException') -or
    !($beforeOutput -match '^FAIL empty old list.*NullReferenceException') -or
    !($beforeOutput -contains 'AttachmentState: 6/8 passed')) {
    throw 'The reduced pre-12B fixture did not reproduce the expected missing-node failures.'
}
Write-Output 'PASS reduced former merge branch reproduces the two missing-node failures (expected exit 1).'

$executable = Join-Path $output 'AttachmentStateTests.exe'
& $compiler /nologo /target:exe /platform:x64 /utf8output /codepage:65001 "/out:$executable" @references `
    (Join-Path $root 'app\AttachmentState.cs') $testSource
if ($LASTEXITCODE) { exit $LASTEXITCODE }
& $executable
exit $LASTEXITCODE
