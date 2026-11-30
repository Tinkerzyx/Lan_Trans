param([switch]$InfoOnly)
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [Text.UTF8Encoding]::new($false)
$root = Split-Path $PSScriptRoot
$version = [IO.File]::ReadAllText((Join-Path $root 'VERSION.txt')).Trim()
$kit = Join-Path $root 'build\gui-acceptance'
$exe = Join-Path $kit "LanTrans-$version.exe"
Write-Host 'LanTrans Windows / Mac 界面真机测试' -ForegroundColor Cyan
Write-Host 'Mac 端直接打开 LanTrans.app，不再运行旧的终端聊天探针。'
if (!(Test-Path -LiteralPath $exe)) { throw '测试程序尚未准备好，请交回 Windows Agent；不需要用户编译。' }
Write-Host '将下方与 Mac 同一局域网的 Windows IPv4 填入 Mac 窗口：'
foreach ($adapter in [Net.NetworkInformation.NetworkInterface]::GetAllNetworkInterfaces()) {
    if ($adapter.OperationalStatus -ne 'Up' -or $adapter.NetworkInterfaceType -eq 'Loopback') { continue }
    foreach ($entry in $adapter.GetIPProperties().UnicastAddresses) {
        if ($entry.Address.AddressFamily -eq 'InterNetwork' -and !$entry.Address.ToString().StartsWith('169.254.')) {
            Write-Host ('  {0}: {1}' -f $adapter.Name, $entry.Address) -ForegroundColor Green
        }
    }
}
if (!$InfoOnly) {
    $running = @(Get-Process -Name 'LanTrans*' -ErrorAction SilentlyContinue | Where-Object { $_.ProcessName -notmatch 'Setup' })
    $other = @($running | Where-Object { !$_.Path -or ![string]::Equals($_.Path, $exe, [StringComparison]::OrdinalIgnoreCase) })
    if ($other.Count) {
        Write-Host '请先从托盘退出旧 LanTrans，再次双击本入口；不会自动结束你的程序。' -ForegroundColor Yellow
        return
    }
    if (!$running.Count) { Start-Process -FilePath $exe -WindowStyle Normal }
    & "$PSScriptRoot\Get-Local-Chat-Fingerprint.ps1"
}
Write-Host '首次连接需把上面的完整指纹与 Mac 确认框逐一比对；一致后才接受。'
Write-Host "Windows 发送样本目录：$kit\send-to-mac"
Write-Host '请先等待派发端接收材料并安排复测；本入口不代表已经通过验收。'
Write-Host '下一步只复测一次：Mac 用“选择文件…”发送合成 gui-900.json，Windows 点“保存附件”并选择新目录。'
Write-Host '普通附件使用文件入口；普通 PNG 也可作为附件。图片消息必须使用“发送图片…”/图片专用入口。'
Write-Host '接收图片消息后按界面明确保存，再检查预览；图片四格式与其他文件矩阵留后续安排。'
Write-Host '记录实际失败/成功时点；若退出则停止，不自动重试或扩大测试。'
Write-Host '请把哪一步成功/失败告诉 Agent；看见附件卡片或“送达”不等于文件已经保存。'
