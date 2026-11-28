param([string]$LibraryRoot = (Join-Path ${env:ProgramFiles(x86)} 'Windows Kits\10\Lib'))
$ErrorActionPreference = 'Stop'
if (!(Test-Path -LiteralPath $LibraryRoot -PathType Container)) { throw "Windows SDK library directory is missing: $LibraryRoot" }
$selected = Get-ChildItem -LiteralPath $LibraryRoot -Directory |
    Where-Object { $_.Name -match '^10\.0\.[0-9]+\.[0-9]+$' } |
    Where-Object {
        (Test-Path -LiteralPath (Join-Path $_.FullName 'um\x64\kernel32.lib') -PathType Leaf) -and
        (Test-Path -LiteralPath (Join-Path $_.FullName 'ucrt\x64\ucrt.lib') -PathType Leaf)
    } |
    Sort-Object { [version]$_.Name } -Descending |
    Select-Object -First 1
if (!$selected) { throw "No complete Windows 10/11 x64 SDK found in: $LibraryRoot" }
$selected.Name
