$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot
$version = [IO.File]::ReadAllText((Join-Path $root 'VERSION.txt')).Trim()
foreach ($name in @("LanTrans-Setup-$version.exe", "LanTrans-Setup-Offline-$version.exe")) {
    $path = Join-Path $root "dist\$name"
    if (!(Test-Path -LiteralPath $path)) { continue }; $process = Start-Process -FilePath $path -ArgumentList '--verify-bundle' -WindowStyle Hidden -Wait -PassThru
    if ($process.ExitCode -ne 0) { throw "Bootstrap embedded resource verification failed: $name" }
    $stream = [IO.File]::OpenRead($path)
    try {
        $reader = [IO.BinaryReader]::new($stream)
        $stream.Position = 0x3c; $pe = $reader.ReadInt32()
        $stream.Position = $pe; if ($reader.ReadUInt32() -ne 0x4550 -or $reader.ReadUInt16() -ne 0x8664) { throw "Not a PE x64 executable: $name" }
        $stream.Position = $pe + 24 + 48
        if ($reader.ReadUInt16() -ne 6 -or $reader.ReadUInt16() -ne 1) { throw "Incorrect minimum Windows version: $name" }
        $stream.Position = $pe + 24 + 112 + 14 * 8
        if ($reader.ReadUInt32() -ne 0 -or $reader.ReadUInt32() -ne 0) { throw "Bootstrap should not depend on the .NET CLR: $name" }
    } finally { $stream.Dispose() }
    Write-Host "PASS native Win7 x64 bootstrap, embedded setup, and offline runtime SHA256 when present: $name"
}
