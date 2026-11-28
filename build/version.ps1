$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot
$version = [IO.File]::ReadAllText((Join-Path $root 'VERSION.txt')).Trim()
if ($version -notmatch '^(0|[1-9][0-9]*)\.[0-9]\.[0-9]$' -or [int]$version.Split('.')[0] -gt 65535) { throw 'Version must use decimal carry: major.0-9.0-9.' }
$managed = @"
using System.Reflection;
[assembly: AssemblyTitle("LanTrans")]
[assembly: AssemblyProduct("LanTrans")]
[assembly: AssemblyVersion("$version.0")]
[assembly: AssemblyFileVersion("$version.0")]
[assembly: AssemblyInformationalVersion("$version")]
namespace LanTrans {
    internal static class ProductVersion {
        internal const string Number = "$version";
        internal const string Title = "LanTrans Ver. $version";
    }
}
"@
$native = "#pragma once`r`n#define LT_PRODUCT_VERSION `"$version`"`r`n#define LT_WINDOW_TITLE_W L`"LanTrans Ver. $version`"`r`n"
foreach ($entry in @{ 'ProductVersion.cs' = $managed; 'ProductVersion.h' = $native }.GetEnumerator()) {
    $path = Join-Path $PSScriptRoot $entry.Key
    if (!(Test-Path -LiteralPath $path) -or [IO.File]::ReadAllText($path) -ne $entry.Value) { [IO.File]::WriteAllText($path, $entry.Value, [Text.UTF8Encoding]::new($false)) }
}
