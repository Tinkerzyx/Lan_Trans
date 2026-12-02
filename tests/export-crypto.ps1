param([switch]$UpdateFixtures, [string]$Python = 'python', [string]$ExternalVectors)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot
$output = Join-Path $root 'build\crypto-reference'
[IO.Directory]::CreateDirectory($output) | Out-Null
if (!(Test-Path "$root\upstream\ipmsg-master\x64\lib\TLib.lib")) { throw 'Run build.ps1 -CoreOnly first.' }
# Fixed identity exists only in this separate reference executable, never in production.
$identity = [IO.File]::ReadAllText("$root\core\DeviceIdentity.cpp")
$original = 'std::string DeviceIdentity::Local() { return FromComponents(MachineGuid(), SystemUuid()); }'
if (!$identity.Contains($original)) { throw 'Review test identity seam after production identity changes.' }
$identity = $identity.Replace($original, 'std::string DeviceIdentity::Local() { return FromComponents("11111111-2222-4333-8444-555555555555", "66666666-7777-4888-9999-aaaaaaaaaaaa"); }')
# Keep the original relative includes working from the generated source directory.
$identity = $identity.Replace('../upstream/', '../../upstream/').Replace('#include "DeviceIdentity.h"', '#include "../../core/DeviceIdentity.h"')
[IO.File]::WriteAllText("$output\DeviceIdentity.cpp", $identity, [Text.UTF8Encoding]::new($false))
$vswhere = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio\Installer\vswhere.exe'
$msbuild = & $vswhere -latest -products '*' -find 'MSBuild\**\Bin\MSBuild.exe' | Select-Object -First 1
if (!$msbuild) { throw 'MSBuild unavailable.' }
$sdk = & "$root\build\windows-sdk.ps1"
& $msbuild "$PSScriptRoot\crypto-reference.vcxproj" /m /nologo /v:minimal /p:Configuration=Release /p:Platform=x64 "/p:WindowsTargetPlatformVersion=$sdk" "/p:ForceImportBeforeCppTargets=$root\build\LanTrans.targets"
if ($LASTEXITCODE) { throw 'Crypto reference build failed.' }
$keys = "$PSScriptRoot\protocol\crypto-test-keys.txt"
$vectors = "$PSScriptRoot\protocol\crypto-reference.txt"
$negative = "$PSScriptRoot\protocol\crypto-negative.json"
if ($UpdateFixtures -and $ExternalVectors) { throw 'Choose fixture regeneration or external verification, not both.' }
if ($UpdateFixtures) {
    $generated = "$output\crypto-reference.txt"
    & "$output\ExportCrypto.exe" generate $keys $generated
    if ($LASTEXITCODE) { throw 'Crypto reference generation failed.' }
    $generatedNegative = "$output\crypto-negative.json"
    & $Python "$PSScriptRoot\protocol\verify_crypto_reference.py" --keys $keys --vectors $generated --negative $generatedNegative --write-negative
    if ($LASTEXITCODE) { throw 'Independent verification failed; fixtures not updated.' }
    Copy-Item -LiteralPath $generated -Destination $vectors
    Copy-Item -LiteralPath $generatedNegative -Destination $negative
}
if ($ExternalVectors) { $vectors = [IO.Path]::GetFullPath($ExternalVectors) }
& "$output\ExportCrypto.exe" verify $keys $vectors
if ($LASTEXITCODE) { throw 'Actual Windows reference verification failed.' }
if ($ExternalVectors) {
    & $Python "$PSScriptRoot\protocol\verify_crypto_reference.py" --keys $keys --vectors $vectors
} else {
    $peer = "$output\python-peer.txt"
    & $Python "$PSScriptRoot\protocol\verify_crypto_reference.py" --keys $keys --vectors $vectors --negative $negative --emit-peer $peer
}
if ($LASTEXITCODE) { throw 'Independent reference verification failed.' }
if (!$ExternalVectors) {
    $directory = "$PSScriptRoot\protocol\directory-header-reference.txt"
    & "$output\ExportCrypto.exe" directory-verify $keys $directory
    if ($LASTEXITCODE) { throw 'Actual Windows directory header reference verification failed.' }
    & $Python "$PSScriptRoot\protocol\verify_directory_headers.py" $directory
    if ($LASTEXITCODE) { throw 'Independent directory header reference verification failed.' }
    $freshDirectory = "$output\directory-header-reference.txt"
    & "$output\ExportCrypto.exe" directory-generate $keys $freshDirectory
    if ($LASTEXITCODE) { throw 'Actual Windows directory header generation failed.' }
    & $Python "$PSScriptRoot\protocol\verify_directory_headers.py" $freshDirectory
    if ($LASTEXITCODE) { throw 'Independent fresh directory header verification failed.' }
    & "$output\ExportCrypto.exe" verify $keys $peer
    if ($LASTEXITCODE) { throw 'Actual Windows engine rejected the independent Python peer frames.' }
    $capabilities = "$PSScriptRoot\protocol\crypto-capability-reference.txt"
    & "$output\ExportCrypto.exe" verify $keys $capabilities
    if ($LASTEXITCODE) { throw 'Actual Windows capability reference verification failed.' }
    & $Python "$PSScriptRoot\protocol\verify_crypto_reference.py" --keys $keys --vectors $capabilities
    if ($LASTEXITCODE) { throw 'Independent Windows capability reference verification failed.' }
    $files = "$PSScriptRoot\protocol\file-offer-reference.txt"
    & "$output\ExportCrypto.exe" files-verify $keys $files
    if ($LASTEXITCODE) { throw 'Actual Windows file-offer metadata verification failed.' }
    & $Python "$PSScriptRoot\protocol\verify_file_reference.py" $files
    if ($LASTEXITCODE) { throw 'Independent file-offer metadata verification failed.' }
    $capabilityFiles = "$PSScriptRoot\protocol\file-capability-reference.txt"
    & $Python "$PSScriptRoot\protocol\verify_file_capabilities.py" $capabilityFiles
    if ($LASTEXITCODE) { throw 'Independent fixed file capability verification failed.' }
    $freshCapabilityFiles = "$output\file-capability-reference.txt"
    & "$output\ExportCrypto.exe" file-capabilities $keys $freshCapabilityFiles
    if ($LASTEXITCODE) { throw 'Production file capability generation failed.' }
    & $Python "$PSScriptRoot\protocol\verify_file_capabilities.py" $freshCapabilityFiles
    if ($LASTEXITCODE) { throw 'Independent fresh file capability verification failed.' }
    & $Python "$PSScriptRoot\protocol\verify_request_branches.py" $freshCapabilityFiles
    if ($LASTEXITCODE) { throw 'Independent Windows request branch/cache verification failed.' }
    & "$PSScriptRoot\export-directory-stream.ps1" -Python $Python
}
