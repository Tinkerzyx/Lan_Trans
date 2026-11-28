param([string]$OutputPath)
$ErrorActionPreference = 'Stop'
$source = Join-Path (Split-Path $PSScriptRoot) 'assets\LanTrans.ico'
$bytes = [IO.File]::ReadAllBytes($source)
if ($bytes.Length -lt 6 -or [BitConverter]::ToUInt16($bytes, 0) -ne 0 -or [BitConverter]::ToUInt16($bytes, 2) -ne 1) { throw 'Invalid official application ICO.' }
$count = [BitConverter]::ToUInt16($bytes, 4)
if ($count -lt 1 -or $bytes.Length -lt 6 + 16 * $count) { throw 'Official ICO directory is incomplete.' }
$sizes = @()
for ($index = 0; $index -lt $count; $index++) {
    $entry = 6 + 16 * $index
    $width = if ($bytes[$entry] -eq 0) { 256 } else { [int]$bytes[$entry] }
    $height = if ($bytes[$entry + 1] -eq 0) { 256 } else { [int]$bytes[$entry + 1] }
    $length = [BitConverter]::ToUInt32($bytes, $entry + 8)
    $offset = [BitConverter]::ToUInt32($bytes, $entry + 12)
    if ($width -ne $height -or $length -eq 0 -or $offset -lt 6 + 16 * $count -or [long]$offset + $length -gt $bytes.Length) { throw 'Invalid official ICO frame.' }
    $sizes += $width
}
foreach ($size in @(16, 24, 32, 48, 64, 128, 256)) { if ($sizes -notcontains $size) { throw "Official ICO is missing the $size px frame." } }
[IO.File]::WriteAllBytes($OutputPath, $bytes)
