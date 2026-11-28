[CmdletBinding(SupportsShouldProcess)]
param()
$ErrorActionPreference = 'Stop'
$root = [IO.Path]::GetFullPath((Split-Path $PSScriptRoot)).TrimEnd([IO.Path]::DirectorySeparatorChar)
$prefix = $root + [IO.Path]::DirectorySeparatorChar
$version = [IO.File]::ReadAllText((Join-Path $root 'VERSION.txt')).Trim()
$release = Join-Path $root "dist\LanTrans-$version.exe"
if (!(Test-Path -LiteralPath $release)) { throw 'Current single-file release must exist before cleaning.' }
$targets = [Collections.Generic.List[string]]::new()
foreach ($relative in @('dist\compact', 'dist\current', 'dist\integrated', 'build\obj', 'upstream\ipmsg-master\x64', 'upstream\ipmsg-master\src\TLib\x64', 'tests\__pycache__')) {
    $targets.Add((Join-Path $root $relative))
}
foreach ($directory in Get-ChildItem -LiteralPath $PSScriptRoot -Directory) {
    if ($directory.Name -match '^(compact-check|release-check|package-check|ui-final-check|ui-package-check|singlefile-check)-[0-9a-f]{8}$') { $targets.Add($directory.FullName) }
}
foreach ($file in Get-ChildItem -LiteralPath (Join-Path $root 'dist') -File) { if ($file.Name -notmatch '^LanTrans-((Setup-(Offline-)?)|(Win7-(Setup-)?))?\d+\.\d+\.\d+\.exe$') { $targets.Add($file.FullName) } }
foreach ($relative in @('ipmsg-source.zip', 'LanTrans-win-x64-integrated.zip', 'LanTrans-win-x64-preview.zip', 'LanTrans-win-x64.zip', 'imports-core.txt', 'preview.png', 'build\embedded-engine.gz', 'build\ui-package-check-path.txt', 'build\verified-engine-path.txt', 'build\LanTrans.ico', 'build\native\LanTrans.Engine.pdb', 'build\native\LanTrans.Engine.lib', 'build\native\LanTrans.Engine.exp')) {
    $targets.Add((Join-Path $root $relative))
}
foreach ($file in Get-ChildItem -LiteralPath $root -File -Filter '*.log') { $targets.Add($file.FullName) }
foreach ($file in Get-ChildItem -LiteralPath $PSScriptRoot -File -Filter 'LanTrans.Engine.legacy-*.dll') { $targets.Add($file.FullName) }
$runningPaths = @(Get-Process -ErrorAction SilentlyContinue | ForEach-Object { try { if ($_.Path) { $_.Path } } catch {} })
$removed = [Collections.Generic.List[object]]::new()
$skipped = [Collections.Generic.List[object]]::new()
foreach ($candidate in $targets | Select-Object -Unique) {
    $path = [IO.Path]::GetFullPath($candidate)
    if (!$path.StartsWith($prefix, [StringComparison]::OrdinalIgnoreCase) -or $path.StartsWith((Join-Path $root 'dist\release'), [StringComparison]::OrdinalIgnoreCase)) { throw "Unsafe cleanup target: $path" }
    if (!(Test-Path -LiteralPath $path)) { continue }
    $item = Get-Item -LiteralPath $path -Force
    $descendants = if ($item.PSIsContainer) { @(Get-ChildItem -LiteralPath $path -Force -Recurse) } else { @() }
    if (($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -or @($descendants | Where-Object { $_.Attributes -band [IO.FileAttributes]::ReparsePoint }).Count) {
        $skipped.Add([pscustomobject]@{Path=$path;Reason='Reparse point; not followed'})
        continue
    }
    $directoryPrefix = $path.TrimEnd([IO.Path]::DirectorySeparatorChar) + [IO.Path]::DirectorySeparatorChar
    if (@($runningPaths | Where-Object { $_.Equals($path, [StringComparison]::OrdinalIgnoreCase) -or $_.StartsWith($directoryPrefix, [StringComparison]::OrdinalIgnoreCase) }).Count) {
        $skipped.Add([pscustomobject]@{Path=$path;Reason='Program is running from this target'})
        continue
    }
    $bytes = if ($item.PSIsContainer) { ($descendants | Where-Object { !$_.PSIsContainer } | Measure-Object Length -Sum).Sum } else { $item.Length }
    if ($PSCmdlet.ShouldProcess($path, 'Remove obsolete release or regenerable build artifacts')) {
        try {
            Remove-Item -LiteralPath $path -Recurse -Force
            $removed.Add([pscustomobject]@{Path=$path;Bytes=[long]$bytes})
        } catch { $skipped.Add([pscustomobject]@{Path=$path;Reason=$_.Exception.Message}) }
    }
}
$report = [pscustomobject]@{
    Release=$release
    RemovedBytes=[long](($removed | Measure-Object Bytes -Sum).Sum)
    Removed=$removed.ToArray()
    Skipped=$skipped.ToArray()
    Preserved='Application/core/upstream source, build scripts, current native test DLL, current release, user settings/history/received files and registry data'
}
if (!$WhatIfPreference) { $report | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath (Join-Path $PSScriptRoot 'cleanup-report.json') -Encoding UTF8 }
$report | Select-Object Release, @{Name='FreedMiB';Expression={[Math]::Round($_.RemovedBytes/1MB,2)}}, @{Name='RemovedTargets';Expression={$_.Removed.Count}}, @{Name='SkippedTargets';Expression={$_.Skipped.Count}}
if ($skipped.Count) { $skipped | Format-Table -AutoSize }
