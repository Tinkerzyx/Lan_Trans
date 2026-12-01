param([switch]$UpdateFixtures, [string]$Python = 'python')
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot
$output = Join-Path $root 'build\directory-stream-reference'
[IO.Directory]::CreateDirectory($output) | Out-Null
# TEST executable only: bypass product startup/settings/sockets in ctor/dtor.
# All actual SendDirFile/MakeDirHeader/OpenSendFile/SendFile code stays unchanged.
$source = [IO.File]::ReadAllText("$root\upstream\ipmsg-master\src\mainwin.cpp")
$ctor = [regex]'(?s)TMainWin::TMainWin\(Param \*_param, TWin \*_parent\) : TWin\(_parent\)\s*\{.*?\n\}'
$dtor = [regex]'(?s)TMainWin::~TMainWin\(\)\s*\{.*?\n\}'
if ($ctor.Matches($source).Count -ne 1 -or $dtor.Matches($source).Count -ne 1) { throw 'Review test startup seam after upstream changes.' }
if (!$ctor.Match($source).Value.Contains('cfg->ReadRegistry()') -or !$dtor.Match($source).Value.Contains('Terminate()')) { throw 'Unexpected product startup/cleanup seam.' }
$source = $ctor.Replace($source, @'
TMainWin::TMainWin(Param *, TWin *parent) : TWin(parent) {
    className=nullptr; msgMng=nullptr; terminateFlg=true;
    cfg=new Cfg(Addr("127.0.0.1"),0);
    cfg->IoBufMax=4096; cfg->fileTransOpt=0;
}
'@)
$source = $dtor.Replace($source, 'TMainWin::~TMainWin() { delete cfg; }')
$source = $source.Replace('#include "ipmsg.h"', '#include "../../upstream/ipmsg-master/src/ipmsg.h"').Replace('../../../build/', '../../build/').Replace('../../../core/', '../../core/').Replace('#include "toast/toast.h"', '#include "../../upstream/ipmsg-master/src/toast/toast.h"')
[IO.File]::WriteAllText("$output\MainWin.cpp", $source, [Text.UTF8Encoding]::new($false))
$vswhere = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio\Installer\vswhere.exe'
$msbuild = & $vswhere -latest -products '*' -find 'MSBuild\**\Bin\MSBuild.exe' | Select-Object -First 1
if (!$msbuild) { throw 'MSBuild unavailable.' }
$sdk = & "$root\build\windows-sdk.ps1"
& $msbuild "$PSScriptRoot\crypto-reference.vcxproj" /m /nologo /v:minimal /p:Configuration=Release /p:Platform=x64 /p:DirectoryStreamReference=true "/p:WindowsTargetPlatformVersion=$sdk" "/p:ForceImportBeforeCppTargets=$root\build\LanTrans.targets"
if ($LASTEXITCODE) { throw 'Directory stream reference build failed.' }
$scratch = Join-Path $output ('run-' + [guid]::NewGuid().ToString('N'))
$resolved = [IO.Path]::GetFullPath($scratch)
if (!$resolved.StartsWith([IO.Path]::GetFullPath($output) + [IO.Path]::DirectorySeparatorChar, [StringComparison]::OrdinalIgnoreCase)) { throw 'Scratch outside directory reference workspace.' }
[IO.Directory]::CreateDirectory($resolved) | Out-Null
$generated = "$output\windows-directory-stream-reference.txt"
$fixed = "$PSScriptRoot\protocol\windows-directory-stream-reference.txt"
$mac = "$PSScriptRoot\protocol\macos-directory-stream-reference.txt"
try {
    & "$output\ExportDirectoryStream.exe" generate $resolved $generated
    if ($LASTEXITCODE) { throw 'Actual SendDirFile tree generation failed.' }
    & $Python "$PSScriptRoot\protocol\verify_directory_stream.py" windows $generated
    if ($LASTEXITCODE) { throw 'Independent fresh tree verification failed.' }
    if ($UpdateFixtures) { Copy-Item -LiteralPath $generated -Destination $fixed }
    foreach ($fixture in @($fixed, $generated, $mac)) {
        & "$output\ExportDirectoryStream.exe" verify $fixture
        if ($LASTEXITCODE) { throw "Original decoder failed: $fixture" }
    }
    & $Python "$PSScriptRoot\protocol\verify_directory_stream.py" windows $fixed
    if ($LASTEXITCODE) { throw 'Independent fixed tree verification failed.' }
    & $Python "$PSScriptRoot\protocol\verify_directory_stream.py" mac $mac
    if ($LASTEXITCODE) { throw 'Independent Mac tree verification failed.' }
} finally {
    # Only this resolved, GUID-owned workspace is removed; never user sources.
    if (Test-Path -LiteralPath $resolved) { Remove-Item -LiteralPath $resolved -Recurse -Force }
}
