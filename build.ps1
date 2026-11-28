param([switch]$CoreOnly, [string]$OutputDirectory)
$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
$vswhere = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio\Installer\vswhere.exe'
$msbuild = & $vswhere -latest -products '*' -requires Microsoft.Component.MSBuild -find 'MSBuild\**\Bin\MSBuild.exe' | Select-Object -First 1
if (!$msbuild) {
    $installation = & $vswhere -latest -products '*' -property installationPath
    if ($installation) { $msbuild = Join-Path $installation 'MSBuild\Current\Bin\MSBuild.exe' }
}
if (!$msbuild) { throw 'Install Visual Studio C++ desktop build tools.' }
$sdk = Get-ChildItem "${env:ProgramFiles(x86)}\Windows Kits\10\Lib" -Directory | Sort-Object Name -Descending | Select-Object -First 1 -ExpandProperty Name
$source = Join-Path $root 'upstream\ipmsg-master'
& (Join-Path $root 'build\branding.ps1')
$common = @('/m', '/nologo', '/v:minimal', '/p:Configuration=Release', '/p:Platform=x64', '/p:PlatformToolset=v143', "/p:WindowsTargetPlatformVersion=$sdk", '/p:PreBuildEventUseInBuild=false', '/p:PostBuildEventUseInBuild=false')
Push-Location $source
try {
    foreach ($project in @('src\TLib\TLib.vcxproj', 'external\sqlite3\sqlite3.vcxproj', "$root\core\LanTrans.Engine.vcxproj")) {
        & $msbuild $project @common '/p:BuildProjectReferences=false' "/p:ForceImportBeforeCppTargets=$root\build\LanTrans.targets"
        if ($LASTEXITCODE) { throw "Build failed: $project" }
    }
} finally { Pop-Location }
$version = [IO.File]::ReadAllText((Join-Path $root 'VERSION.txt')).Trim()
$output = if ($OutputDirectory) { [IO.Path]::GetFullPath($OutputDirectory) } else { Join-Path $root 'dist' }
$executable = Join-Path $output "LanTrans-$version.exe"
if (!$CoreOnly) {
    [IO.Directory]::CreateDirectory($output) | Out-Null
    $resources = & (Join-Path $root 'build\resources.ps1')
    $framework = Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319'
    $references = @('System.dll','System.Core.dll','System.Xml.dll','System.Xml.Linq.dll','System.Windows.Forms.dll','System.Drawing.dll','WPF\WindowsBase.dll','WPF\PresentationCore.dll','WPF\PresentationFramework.dll','System.Xaml.dll') | ForEach-Object { '/reference:' + (Join-Path $framework $_) }
    $references += Join-Path $root 'build\ProductVersion.cs'
    $sources = @(Get-ChildItem -LiteralPath (Join-Path $root 'app') -Filter '*.cs' | Select-Object -ExpandProperty FullName)
    & (Join-Path $framework 'csc.exe') /nologo /target:winexe /platform:x64 /optimize+ /utf8output @resources "/win32icon:$root\build\LanTrans.ico" "/out:$executable" @references @sources (Join-Path $root 'distribution\UpdateContract.cs')
    if ($LASTEXITCODE) { throw 'UI build failed.' }
}
Write-Host "Output: $executable"
