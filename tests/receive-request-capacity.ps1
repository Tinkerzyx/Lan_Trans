$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot
$executable = Join-Path $root 'build\crypto-reference\ExportCrypto.exe'
if (!(Test-Path -LiteralPath $executable)) { throw 'Run the existing export-crypto CI build step first.' }
& $executable receive-capacity (Join-Path $PSScriptRoot 'protocol\crypto-test-keys.txt') '-'
if ($LASTEXITCODE) { throw "Production receive request capacity regression failed (exit $LASTEXITCODE)." }
