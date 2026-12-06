param([string]$AppDirectory, [string]$Executable)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot
if (!$Executable) {
    $version = [IO.File]::ReadAllText((Join-Path $root 'VERSION.txt')).Trim()
    $Executable = if ($AppDirectory) { Join-Path $AppDirectory "LanTrans-$version.exe" } else { Join-Path $root "dist\LanTrans-$version.exe" }
    if ($AppDirectory -and !(Test-Path -LiteralPath $Executable)) { $Executable = Join-Path $AppDirectory 'LanTrans.exe' }
}
$testDirectory = Join-Path $root ('build\singlefile-check-' + [Guid]::NewGuid().ToString('N').Substring(0,8))
[IO.Directory]::CreateDirectory($testDirectory) | Out-Null
Copy-Item -LiteralPath $Executable -Destination (Join-Path $testDirectory 'LanTrans.exe')
$resources = & (Join-Path $root 'build\resources.ps1')
$framework = Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319'
$references = @('System.dll','System.Core.dll','System.Xml.dll','System.Xml.Linq.dll','System.Windows.Forms.dll','System.Drawing.dll','WPF\WindowsBase.dll','WPF\PresentationCore.dll','WPF\PresentationFramework.dll','System.Xaml.dll') | ForEach-Object { '/reference:' + (Join-Path $framework $_) }
$references += Join-Path $root 'build\ProductVersion.cs'
$sources = @(Get-ChildItem -LiteralPath (Join-Path $root 'app') -Filter '*.cs' | Select-Object -ExpandProperty FullName)
& (Join-Path $framework 'csc.exe') /nologo /debug:full /optimize- /target:winexe /platform:x64 /main:UiSmoke @resources "/win32manifest:$root\app\app.manifest" "/out:$testDirectory\UiSmoke.exe" @references @sources "$root\distribution\UpdateContract.cs" "$root\tests\UiSmoke.cs"
if ($LASTEXITCODE) { throw 'UI smoke test compilation failed.' }
$port = 0
for ($attempt = 0; $attempt -lt 100; $attempt++) {
    $probe = [Net.Sockets.TcpListener]::new([Net.IPAddress]::Any, 0)
    $udp = [Net.Sockets.UdpClient]::new()
    try {
        $probe.Start()
        $candidate = $probe.LocalEndpoint.Port
        $udp.Client.Bind([Net.IPEndPoint]::new([Net.IPAddress]::Any, $candidate))
        $port = $candidate
        break
    } catch {} finally { $probe.Stop(); $udp.Dispose() }
}
if (!$port) { throw 'No TCP/UDP port available for UI test.' }
$errorLog = Join-Path $root 'ui-connected.png.error.txt'
if (Test-Path -LiteralPath $errorLog) { Remove-Item -LiteralPath $errorLog }
$process = Start-Process "$testDirectory\UiSmoke.exe" -ArgumentList $port, "$root\ui-connected.png" -WindowStyle Hidden -PassThru
if (!$process.WaitForExit(40000)) { $process.Kill(); throw 'UI smoke test timed out.' }
if ($process.ExitCode) {
    if (Test-Path -LiteralPath $errorLog) { throw (Get-Content -LiteralPath $errorLog -Raw) }
    throw 'UI smoke test failed.'
}
Write-Host 'PASS WPF startup, settings, notifications, attachments, device-history isolation, image cache and viewer, preview-print choices and original-recipient routing with a fake printer'
$cachePath = Join-Path $root 'build\verified-engine-path.txt'
Write-Host "Verified cached engine path: $(Get-Content -LiteralPath $cachePath -Raw)"
