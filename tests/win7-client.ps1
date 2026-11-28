param([switch]$StartHidden)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot
$directory = Join-Path $root ('build\win7-client-check-' + [Guid]::NewGuid().ToString('N').Substring(0,8))
[IO.Directory]::CreateDirectory($directory) | Out-Null
$executable = Join-Path $directory 'LanTrans.exe'
Copy-Item -LiteralPath "$root\build\win7\LanTrans-Win7.exe" -Destination $executable
$port = 0
for ($attempt = 0; $attempt -lt 100; $attempt++) {
    $tcp = [Net.Sockets.TcpListener]::new([Net.IPAddress]::Any,0); $udp = [Net.Sockets.UdpClient]::new()
    try { $tcp.Start(); $candidate = $tcp.LocalEndpoint.Port; $udp.Client.Bind([Net.IPEndPoint]::new([Net.IPAddress]::Any,$candidate)); if (Test-Path "$env:LOCALAPPDATA\LanTrans\win7-test-$candidate") { continue }; $port=$candidate; break }
    catch {} finally { $tcp.Stop(); $udp.Dispose() }
}
if (!$port) { throw 'No test port available.' }
$arguments = @('--test-port', $port)
if ($StartHidden) { $arguments += '--start-hidden' }
$style = if ($StartHidden) { 'Normal' } else { 'Hidden' }
$process = Start-Process -FilePath $executable -ArgumentList $arguments -WorkingDirectory $directory -WindowStyle $style -PassThru
$peer = [Net.Sockets.UdpClient]::new([Net.IPEndPoint]::new([Net.IPAddress]::Loopback,0)); $peer.Client.ReceiveTimeout=1000; $peer.Connect([Net.IPAddress]::Loopback,$port)
$sequence=[int][DateTimeOffset]::UtcNow.ToUnixTimeSeconds(); $body='Win7 原生消息：https://example.com/资料'; $token='LT3-' + ('d' * 64); $received=$false
try {
    for($attempt=0;$attempt -lt 30;$attempt++) {
        if($process.HasExited) { throw 'Win7 client exited during startup.' }
        $packet=[Text.Encoding]::UTF8.GetBytes("1:$sequence`:$token`:WIN7-TEST:8388896:$body"+[char]0); [void]$peer.Send($packet,$packet.Length)
        try { $sender=[Net.IPEndPoint]::new([Net.IPAddress]::Any,0); $reply=[Text.Encoding]::UTF8.GetString($peer.Receive([ref]$sender)) -split ':',6; if($reply.Count -eq 6 -and (([int64]$reply[4]) -band 255) -eq 33 -and $reply[5].TrimEnd([char]0) -eq "$sequence") { $received=$true; break } } catch [Net.Sockets.SocketException] {}
        Start-Sleep -Milliseconds 300
    }
    if(!$received) { throw 'Win7 client did not acknowledge a LAN message.' }
    $path=Join-Path $env:LOCALAPPDATA "LanTrans\win7-test-$port\history.xml"; $saved=$false
    for($attempt=0;$attempt -lt 30;$attempt++) {
        if(Test-Path -LiteralPath $path) { try { $xml=[xml](Get-Content -LiteralPath $path -Raw -Encoding UTF8); if(@($xml.state.messages.message | Where-Object { $_.body -eq $body -and $_.peer -match '^device-[0-9a-f]{64}$' }).Count) { $saved=$true; break } } catch {} }
        Start-Sleep -Milliseconds 250
    }
    if(!$saved) { throw 'Win7 client did not persist the device-identified received message.' }
    $process.Refresh(); if($StartHidden -and $process.MainWindowHandle -ne [IntPtr]::Zero){throw 'Native startup must remain in tray while communication is running.'}; $module=@($process.Modules | Where-Object ModuleName -eq 'LanTrans.Engine.dll')
    if($module.Count -ne 1) { throw 'Native engine was not loaded in the client process.' }
    if(@(Get-ChildItem -LiteralPath $directory -Force).Count -ne 1) { throw 'Unexpected dependencies beside client EXE.' }
    Write-Host 'PASS native GUI client startup, embedded in-process engine, LAN receipt, stable peer identity and UTF-8 history'
} finally { $peer.Dispose(); if(!$process.HasExited) { $process.Kill(); [void]$process.WaitForExit(10000) }; $process.Dispose() }
