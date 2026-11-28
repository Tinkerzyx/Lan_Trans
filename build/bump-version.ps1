param([switch]$Check)
$ErrorActionPreference = 'Stop'
function Next-Version([string]$Version) {
    if ($Version -notmatch '^(0|[1-9][0-9]*)\.[0-9]\.[0-9]$') { throw 'Invalid decimal version.' }
    $parts = $Version.Split('.') | ForEach-Object { [int]$_ }
    $number = $parts[0] * 100 + $parts[1] * 10 + $parts[2] + 1
    $major = [int][Math]::Floor($number / 100)
    if ($major -gt 65535) { throw 'Version exceeds Windows file version capacity.' }
    return "$major.$([int][Math]::Floor(($number % 100) / 10)).$($number % 10)"
}
if ($Check) {
    foreach ($entry in @{ '0.1.0'='0.1.1'; '0.1.9'='0.2.0'; '0.9.9'='1.0.0'; '9.9.9'='10.0.0' }.GetEnumerator()) {
        if ((Next-Version $entry.Key) -ne $entry.Value) { throw 'Decimal carry regression.' }
    }
    Write-Host 'PASS decimal version increments and carries'
} else {
    $path = Join-Path (Split-Path $PSScriptRoot) 'VERSION.txt'
    $next = Next-Version ([IO.File]::ReadAllText($path).Trim())
    [IO.File]::WriteAllText($path, $next + "`n", [Text.UTF8Encoding]::new($false))
    Write-Host "Version: $next (rebuild to apply)"
}
