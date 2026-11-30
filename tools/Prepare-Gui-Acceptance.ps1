param([switch]$SkipBuild, [ValidatePattern('^[0-9a-f]{40}$')][string]$SourceSha = $env:GITHUB_SHA)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot
if (!$SourceSha) {
    $SourceSha = & git -C $root rev-parse HEAD
    if ($LASTEXITCODE -or $SourceSha -notmatch '^[0-9a-f]{40}$') { throw 'Cannot determine source SHA; pass -SourceSha explicitly.' }
}
$output = Join-Path $root 'build\gui-acceptance'
if (!$SkipBuild) {
    & "$root\build.ps1" -OutputDirectory $output
    if ($LASTEXITCODE) { throw 'GUI acceptance build failed.' }
}
$version = [IO.File]::ReadAllText((Join-Path $root 'VERSION.txt')).Trim()
$executable = Join-Path $output "LanTrans-$version.exe"
if (!(Test-Path -LiteralPath $executable)) { throw 'Build the current GUI acceptance app first.' }
$data = Join-Path $output 'send-to-mac'
[IO.Directory]::CreateDirectory($data) | Out-Null
[IO.File]::WriteAllBytes((Join-Path $data 'empty.bin'), [byte[]]@())
[IO.File]::WriteAllBytes((Join-Path $data 'boundary-17.bin'), [byte[]](0..16))
[IO.File]::WriteAllBytes((Join-Path $data 'pixel.png'), [Convert]::FromBase64String('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+aL1kAAAAASUVORK5CYII='))
$block = [byte[]](0..255)
$stream = [IO.File]::Create((Join-Path $data 'sample-1MiB.bin'))
try { for ($i = 0; $i -lt 4096; $i++) { $stream.Write($block, 0, $block.Length) } } finally { $stream.Dispose() }
[IO.File]::WriteAllText((Join-Path $data '中文资料.txt'), "LanTrans GUI test`r`n中文与表情 👋`r`n", [Text.UTF8Encoding]::new($false))
Copy-Item -LiteralPath (Join-Path $root 'tests\fixtures\gui-900.json') -Destination (Join-Path $data 'gui-900.json')
$manifest = @(@('empty.bin','boundary-17.bin','pixel.png','sample-1MiB.bin','中文资料.txt','gui-900.json') | ForEach-Object { Get-Item -LiteralPath (Join-Path $data $_) } | ForEach-Object {
    [pscustomobject]@{name=$_.Name; bytes=$_.Length; sha256=(Get-FileHash -LiteralPath $_.FullName -Algorithm SHA256).Hash.ToLowerInvariant()}
})
[IO.File]::WriteAllText((Join-Path $output 'expected-files.json'), ($manifest | ConvertTo-Json), [Text.UTF8Encoding]::new($false))
Copy-Item -LiteralPath (Join-Path $root 'docs\gui-acceptance-card.md') -Destination (Join-Path $output 'gui-acceptance-card.md')
$executableFile = Get-Item -LiteralPath $executable
$buildManifest = [ordered]@{
    schema = 1
    sourceSha = $SourceSha
    version = $version
    executable = [ordered]@{name=$executableFile.Name; bytes=$executableFile.Length; sha256=(Get-FileHash -LiteralPath $executable -Algorithm SHA256).Hash.ToLowerInvariant()}
    samples = [ordered]@{directory='send-to-mac'; manifest='expected-files.json'}
    operationCard = 'gui-acceptance-card.md'
}
[IO.File]::WriteAllText((Join-Path $output 'acceptance-build.json'), ($buildManifest | ConvertTo-Json -Depth 4), [Text.UTF8Encoding]::new($false))
Write-Host 'Prepared current Windows app and synthetic GUI test files. No app was started or stopped.'
Write-Host 'User entry: tools/Start-Windows-Gui-Test.cmd'
