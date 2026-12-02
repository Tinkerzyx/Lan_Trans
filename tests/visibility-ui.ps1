param()
$ErrorActionPreference='Stop'
$root=Split-Path $PSScriptRoot
$output=Join-Path $root ('build\visibility-ui-'+[Guid]::NewGuid().ToString('N').Substring(0,8))
[IO.Directory]::CreateDirectory($output)|Out-Null
$resources=& "$root\build\resources.ps1"
$framework=Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319'
$references=@('System.dll','System.Core.dll','System.Xml.dll','System.Xml.Linq.dll','System.Windows.Forms.dll','System.Drawing.dll','WPF\WindowsBase.dll','WPF\PresentationCore.dll','WPF\PresentationFramework.dll','System.Xaml.dll')|ForEach-Object {'/reference:'+(Join-Path $framework $_)}
$sources=@(Get-ChildItem -LiteralPath "$root\app" -Filter '*.cs'|Select-Object -ExpandProperty FullName)
& "$framework\csc.exe" /nologo /target:winexe /platform:x64 /main:VisibilityUiTests @resources "/out:$output\VisibilityUiTests.exe" @references "$root\build\ProductVersion.cs" @sources "$root\distribution\UpdateContract.cs" "$PSScriptRoot\VisibilityUiTests.cs"
if($LASTEXITCODE){throw 'Visibility UI test compilation failed'}
$port=0
$lastPortError=''
for($attempt=0;$attempt -lt 100;$attempt++){
    $probe=[Net.Sockets.TcpListener]::new([Net.IPAddress]::Any,0);$udp=[Net.Sockets.UdpClient]::new()
    try{$probe.Start();$candidate=$probe.LocalEndpoint.Port;$udp.Client.Bind([Net.IPEndPoint]::new([Net.IPAddress]::Any,$candidate));$port=$candidate;break}catch{$lastPortError=$_.Exception.Message;Start-Sleep -Milliseconds 20}finally{$probe.Stop();$udp.Dispose()}
}
if(!$port){throw "No isolated test port: $lastPortError"}
$test=Start-Process -FilePath "$output\VisibilityUiTests.exe" -ArgumentList $port,$output -WindowStyle Hidden -PassThru
if(!$test.WaitForExit(40000)){throw 'Visibility UI test timed out; inspect isolated test process'}
if($test.ExitCode){if(Test-Path "$output\error.txt"){Get-Content "$output\error.txt"};throw 'Visibility UI test failed'}
Write-Host "PASS Windows visibility UI: $output"
