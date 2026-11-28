param([string]$Executable, [switch]$StartHidden)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot
if (!$Executable) { $version = [IO.File]::ReadAllText((Join-Path $root 'VERSION.txt')).Trim(); $Executable = Join-Path $root "dist\LanTrans-$version.exe" }
$directory = Join-Path $root ('build\singlefile-check-' + [Guid]::NewGuid().ToString('N').Substring(0,8))
[IO.Directory]::CreateDirectory($directory) | Out-Null
$standalone = Join-Path $directory 'LanTrans.exe'
Copy-Item -LiteralPath $Executable -Destination $standalone
$port = 0
for ($attempt = 0; $attempt -lt 100; $attempt++) {
    $tcp = [Net.Sockets.TcpListener]::new([Net.IPAddress]::Any, 0)
    $udp = [Net.Sockets.UdpClient]::new()
    try {
        $tcp.Start()
        $candidate = $tcp.LocalEndpoint.Port
        $udp.Client.Bind([Net.IPEndPoint]::new([Net.IPAddress]::Any, $candidate))
        if (Test-Path -LiteralPath (Join-Path $env:LOCALAPPDATA "LanTrans\$candidate")) { continue }
        $port = $candidate
        break
    } catch { $lastPortError = $_.Exception.Message } finally { $tcp.Stop(); $udp.Dispose() }
}
if (!$port) { throw "No unused test port available: $lastPortError" }
$arguments = @('--port', $port)
if ($StartHidden) { $arguments += '--start-hidden' }
$style = if ($StartHidden) { 'Normal' } else { 'Hidden' }
$process = Start-Process -FilePath $standalone -ArgumentList $arguments -WorkingDirectory $directory -WindowStyle $style -PassThru
$peer = [Net.Sockets.UdpClient]::new([Net.IPEndPoint]::new([Net.IPAddress]::Loopback, 0))
$peer.Client.ReceiveTimeout = 1000
$peer.Connect([Net.IPAddress]::Loopback, $port)
$sequence = [int][DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
$body = '单文件部署验收：https://example.com/资料?q=测试'
$token = 'LT3-' + ('d' * 64)
$received = $false
try {
    for ($attempt = 0; $attempt -lt 30; $attempt++) {
        if ($process.HasExited) { throw 'Standalone executable exited before becoming ready.' }
        $bytes = [Text.Encoding]::UTF8.GetBytes("1:$sequence`:$token`:DEPLOYMENT-CHECK:8388896:$body" + [char]0)
        [void]$peer.Send($bytes, $bytes.Length)
        try {
            $sender = [Net.IPEndPoint]::new([Net.IPAddress]::Any, 0)
            $reply = [Text.Encoding]::UTF8.GetString($peer.Receive([ref]$sender)) -split ':',6
            if ($reply.Count -eq 6 -and (([int64]$reply[4]) -band 255) -eq 33 -and $reply[5].TrimEnd([char]0) -eq "$sequence") { $received = $true; break }
        } catch [Net.Sockets.SocketException] {}
        Start-Sleep -Milliseconds 300
    }
    if (!$received) { throw 'Standalone executable did not acknowledge a LAN message.' }
    $history = Join-Path $env:LOCALAPPDATA "LanTrans\$port\history.xml"
    $persisted = $false
    for ($attempt = 0; $attempt -lt 30; $attempt++) {
        if (Test-Path -LiteralPath $history) {
            try {
                $xml = [xml](Get-Content -LiteralPath $history -Raw -Encoding UTF8)
                if (@($xml.lantrans.messages.message | Where-Object { $_.body -eq $body }).Count) { $persisted = $true; break }
            } catch {}
        }
        Start-Sleep -Milliseconds 200
    }
    if (!$persisted) { throw 'Standalone application did not persist the received message.' }
    $process.Refresh()
    if ($StartHidden -and $process.MainWindowHandle -ne [IntPtr]::Zero) { throw 'Startup must remain in the tray while communication is running.' }
    $module = @($process.Modules | Where-Object ModuleName -eq 'LanTrans.Engine.dll')
    $cacheRoot = [IO.Path]::GetFullPath((Join-Path $env:LOCALAPPDATA 'LanTrans\runtime')) + [IO.Path]::DirectorySeparatorChar
    if ($module.Count -ne 1 -or !$module[0].FileName.StartsWith($cacheRoot, [StringComparison]::OrdinalIgnoreCase)) { throw 'Engine must be loaded in the application process from verified cache.' }
    if (@(Get-ChildItem -LiteralPath $directory -Force).Count -ne 1) { throw 'Standalone application created dependencies beside the EXE.' }
    if (@(Get-CimInstance Win32_Process | Where-Object ParentProcessId -eq $process.Id).Count) { throw 'Standalone application must not launch a child engine process.' }
    Write-Host 'PASS actual EXE copied alone: no config or adjacent DLL, in-process cached engine, LAN receipt, UTF-8/link-text persistence and no child process'
} finally {
    $peer.Dispose()
    if (!$process.HasExited) { $process.Kill(); [void]$process.WaitForExit(10000) }
    $process.Dispose()
}
