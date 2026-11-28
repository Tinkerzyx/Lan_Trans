param([switch]$InfoOnly)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot
[Console]::OutputEncoding = [Text.UTF8Encoding]::new($false)
Write-Host 'LanTrans 双机发现测试：Windows 端' -ForegroundColor Cyan
Write-Host '请让两台电脑连接同一个普通局域网，保持 Windows 客户端运行。'
Write-Host '把下面 Wi-Fi/以太网对应的 IPv4 填入 Mac 测试启动器；端口为 2425。'
$found = $false
foreach ($adapter in [Net.NetworkInformation.NetworkInterface]::GetAllNetworkInterfaces()) {
    if ($adapter.OperationalStatus -ne 'Up' -or $adapter.NetworkInterfaceType -eq 'Loopback') { continue }
    foreach ($entry in $adapter.GetIPProperties().UnicastAddresses) {
        if ($entry.Address.AddressFamily -eq 'InterNetwork' -and !$entry.Address.ToString().StartsWith('169.254.')) {
            Write-Host ('  {0}: {1}' -f $adapter.Name, $entry.Address) -ForegroundColor Green
            $found = $true
        }
    }
}
if (!$found) { Write-Host '未发现可用 IPv4，请先连接 Wi-Fi 或网线。' -ForegroundColor Yellow }
Write-Host '如果有多张网卡，请选与 Mac 同一局域网的地址。不要填写公网出口 IP。'
if (!$InfoOnly) {
    $running = @(Get-Process -Name 'LanTrans*' -ErrorAction SilentlyContinue | Where-Object { $_.ProcessName -notmatch 'Setup' })
    if ($running.Count) {
        Write-Host '检测到 LanTrans 已运行，请从托盘打开它，暂不重复启动。'
    } else {
        $version = [IO.File]::ReadAllText((Join-Path $root 'VERSION.txt')).Trim()
        $executable = Join-Path $root "dist\LanTrans-$version.exe"
        if (!(Test-Path -LiteralPath $executable)) { throw 'Windows 测试程序尚未准备好，请把本条错误交回 Windows Agent，不需要自行编译。' }
        Start-Process -FilePath $executable
        Write-Host '已打开现有 Windows 客户端。'
    }
}
Write-Host ''
Write-Host 'Mac 端双击 tools/Start-Mac-Lan-Test.command，填写上面的 Windows IPv4。'
Write-Host '观察 Windows 联系人列表是否出现“同名测试设备”（开发探针）。'
Write-Host '请保留 Windows 截图和 Mac 生成的报告；这轮只测试发现，不发送聊天或文件。'
