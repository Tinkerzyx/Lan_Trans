param([switch]$SkipBuild)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot
$output = Join-Path $root 'build\gui-acceptance'
if (!$SkipBuild) {
    & "$root\build.ps1" -OutputDirectory $output
    if ($LASTEXITCODE) { throw 'GUI acceptance build failed.' }
}
$version = [IO.File]::ReadAllText((Join-Path $root 'VERSION.txt')).Trim()
if (!(Test-Path -LiteralPath (Join-Path $output "LanTrans-$version.exe"))) { throw 'Build the current GUI acceptance app first.' }
$data = Join-Path $output 'send-to-mac'
[IO.Directory]::CreateDirectory($data) | Out-Null
[IO.File]::WriteAllBytes((Join-Path $data 'empty.bin'), [byte[]]@())
[IO.File]::WriteAllBytes((Join-Path $data 'boundary-17.bin'), [byte[]](0..16))
[IO.File]::WriteAllBytes((Join-Path $data 'pixel.png'), [Convert]::FromBase64String('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+aL1kAAAAASUVORK5CYII='))
$block = [byte[]](0..255)
$stream = [IO.File]::Create((Join-Path $data 'sample-1MiB.bin'))
try { for ($i = 0; $i -lt 4096; $i++) { $stream.Write($block, 0, $block.Length) } } finally { $stream.Dispose() }
[IO.File]::WriteAllText((Join-Path $data '中文资料.txt'), "LanTrans GUI test`r`n中文与表情 👋`r`n", [Text.UTF8Encoding]::new($false))
$manifest = @(@('empty.bin','boundary-17.bin','pixel.png','sample-1MiB.bin','中文资料.txt') | ForEach-Object { Get-Item -LiteralPath (Join-Path $data $_) } | ForEach-Object {
    [pscustomobject]@{name=$_.Name; bytes=$_.Length; sha256=(Get-FileHash -LiteralPath $_.FullName -Algorithm SHA256).Hash.ToLowerInvariant()}
})
[IO.File]::WriteAllText((Join-Path $output 'expected-files.json'), ($manifest | ConvertTo-Json), [Text.UTF8Encoding]::new($false))
Write-Host 'Prepared current Windows app and synthetic GUI test files. No app was started or stopped.'
Write-Host 'User entry: tools/Start-Windows-Gui-Test.cmd'
