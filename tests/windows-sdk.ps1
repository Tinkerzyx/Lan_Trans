$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot
$fixture = Join-Path $root ('build\sdk-check-' + [Guid]::NewGuid().ToString('N').Substring(0,8))
foreach ($name in @('wdf', '10.0.99.0', '10.0.100.0', '10.0.999.0')) {
    $versionRoot = Join-Path $fixture $name
    foreach ($relative in @('um\x64\kernel32.lib', 'ucrt\x64\ucrt.lib')) {
        if ($name -eq '10.0.999.0' -and $relative.StartsWith('ucrt')) { continue }
        $library = Join-Path $versionRoot $relative
        [IO.Directory]::CreateDirectory((Split-Path $library)) | Out-Null
        [IO.File]::WriteAllBytes($library, [byte[]]@())
    }
}
$selected = & "$root\build\windows-sdk.ps1" -LibraryRoot $fixture
if ($selected -ne '10.0.100.0') { throw "Wrong SDK selected: $selected" }
$empty = Join-Path $fixture 'empty'
[IO.Directory]::CreateDirectory($empty) | Out-Null
$rejected = $false
try { & "$root\build\windows-sdk.ps1" -LibraryRoot $empty | Out-Null }
catch {
    if ($_.Exception.Message -notlike 'No complete Windows 10/11 x64 SDK found*') { throw }
    $rejected = $true
}
if (!$rejected) { throw 'An SDK-free environment was accepted.' }
Write-Host 'PASS SDK selection ignores wdf/incomplete installs, sorts numerically and rejects missing SDKs'
