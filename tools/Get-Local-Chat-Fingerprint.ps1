param([ValidateRange(1,65535)][int]$Port = 2425, [ValidateRange(1,15)][int]$TimeoutSeconds = 5, [switch]$AsJson)
$ErrorActionPreference = 'Stop'
# Separate TEST diagnostic. Only requests the local client's PUBLIC key.
# Never an identity override in the production client, never reads private keys.
$sha = [Security.Cryptography.SHA256]::Create()
$client = [Net.Sockets.UdpClient]::new([Net.Sockets.AddressFamily]::InterNetwork)
try {
    $client.Client.Bind([Net.IPEndPoint]::new([Net.IPAddress]::Loopback,0))
    $client.Client.ReceiveTimeout = 200
    $tokenHash = $sha.ComputeHash([Text.Encoding]::ASCII.GetBytes('LanTrans local public-key fingerprint TEST diagnostic'))
    $token = 'LT3-' + ([BitConverter]::ToString($tokenHash).Replace('-','').ToLowerInvariant())
    $sequence = Get-Random -Minimum 1 -Maximum 1000000000
    # AUTORETOPT prevents reciprocal requests to this diagnostic peer.
    $request = ('1:{0}:{1}:LOCAL-FP-TEST:{2}:40500004' -f $sequence,$token,0x2072) + [char]0
    $bytes = [Text.Encoding]::ASCII.GetBytes($request)
    $destination = [Net.IPEndPoint]::new([Net.IPAddress]::Loopback,$Port)
    $clock = [Diagnostics.Stopwatch]::StartNew(); $nextSend = 0
    while ($clock.ElapsedMilliseconds -lt $TimeoutSeconds * 1000) {
        if ($clock.ElapsedMilliseconds -ge $nextSend) {
            [void]$client.Send($bytes,$bytes.Length,$destination)
            $nextSend = $clock.ElapsedMilliseconds + 500
        }
        $source = [Net.IPEndPoint]::new([Net.IPAddress]::Any,0)
        try { $reply = $client.Receive([ref]$source) }
        catch [Net.Sockets.SocketException] {
            if ($_.Exception.SocketErrorCode -in @('TimedOut','ConnectionReset','ConnectionRefused')) { continue }
            throw
        }
        if (!$source.Address.Equals([Net.IPAddress]::Loopback) -or $source.Port -ne $Port -or $reply.Length -gt 4096) { continue }
        # The key body is ASCII; a legacy header host name may use a code page.
        $fields = [Text.Encoding]::ASCII.GetString($reply).Split([char[]]':',6,[StringSplitOptions]::None)
        [uint32]$command = 0
        if ($fields.Length -ne 6 -or $fields[0] -ne '1' -or ![uint32]::TryParse($fields[4],[ref]$command) -or ($command -band 255) -ne 0x73) { continue }
        $body = $fields[5].Split([char]0)[0]
        $match = [regex]::Match($body,'^(?<caps>[0-9a-f]{1,8}):(?<e>[0-9a-f]{1,8})-(?<n>[0-9a-f]{512})$',[Text.RegularExpressions.RegexOptions]::IgnoreCase)
        if (!$match.Success) { continue }
        $caps = [Convert]::ToUInt32($match.Groups['caps'].Value,16)
        if (($caps -band 0x40100004) -ne 0x40100004 -or [Convert]::ToUInt32($match.Groups['e'].Value,16) -ne 65537) { continue }
        $hex = $match.Groups['n'].Value; $modulus = [byte[]]::new(256)
        for ($i=0;$i -lt 256;$i++) { $modulus[$i] = [Convert]::ToByte($hex.Substring($i*2,2),16) }
        if (($modulus[0] -band 128) -eq 0) { continue }
        # Canonical PKCS#1 DER, identical to Mac SecKey public-key export.
        [byte[]]$der = @([byte]0x30,0x82,0x01,0x0a,0x02,0x82,0x01,0x01,0x00) + $modulus + @([byte]0x02,0x03,0x01,0x00,0x01)
        $fingerprint = [BitConverter]::ToString($sha.ComputeHash($der)).Replace('-','').ToLowerInvariant()
        if ($AsJson) { [pscustomobject]@{algorithm='SHA256-PKCS1-DER';fingerprint=$fingerprint;port=$Port} | ConvertTo-Json -Compress }
        else {
            Write-Host 'Windows public-key SHA-256 (PKCS#1 DER):' -ForegroundColor Cyan
            Write-Host $fingerprint -ForegroundColor Green
            Write-Host 'Compare all 64 characters with the Mac prompt before accepting it.'
        }
        return
    }
    throw 'No valid local LanTrans RSA-2048 public-key response. Keep the Windows client running and give this error to the Agent.'
} finally { $client.Close(); $sha.Dispose() }
