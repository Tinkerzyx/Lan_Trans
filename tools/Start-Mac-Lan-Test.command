#!/bin/bash
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
pause() { printf '\n按回车关闭此窗口。'; read -r reply || true; }
trap pause EXIT
printf 'LanTrans 双机发现测试：Mac 端（开发探针）\n'
printf '请先在 Windows 双击 tools/Start-Lan-Test.cmd，保持聊天窗口运行。\n'
printf '请输入 Windows 启动器显示的 Wi-Fi/以太网 IPv4 地址：'
read -r target
if [[ ! "$target" =~ ^([0-9]{1,3}\.){3}[0-9]{1,3}$ ]]; then
    printf '地址格式不正确，请重新双击启动器，再填写 IPv4。\n'; exit 2
fi
IFS=. read -r a b c d <<< "$target"
for octet in "$a" "$b" "$c" "$d"; do
    if ((10#$octet > 255)); then printf 'IPv4 地址超出范围。\n'; exit 2; fi
done
target="$((10#$a)).$((10#$b)).$((10#$c)).$((10#$d))"
if ((10#$a == 0 || 10#$a >= 224)); then printf '请填写 Windows 的单播局域网地址。\n'; exit 2; fi
output="$root/build/lan-test-$(date +%Y%m%d-%H%M%S)-$$"
mkdir -p "$output"
printf '正在准备探针并执行本机自检，不需要输入开发命令……\n'
if ! bash "$root/tools/check-discovery.sh" >"$output/preflight.log" 2>&1; then
    printf '本机自检失败，请把这个目录交给 Mac Agent：\n%s\n' "$output"; exit 1
fi
printf '开始向 %s:2425 定向测试，约 10 秒。\n' "$target"
printf '请同时观察 Windows 联系人列表中的“同名测试设备”。\n'
printf 'target=%s:2425\ncommit=%s\n' "$target" "$(git -C "$root" rev-parse HEAD)" >"$output/report.txt"
set +e
"$root/build/discovery/discovery-probe" --target "$target" 2425 10000 2>&1 | tee "$output/probe.log"
result=${PIPESTATUS[0]}
set -e
printf 'probe_exit=%s\n' "$result" >>"$output/report.txt"
case "$result" in
    0) printf '\n探针正常结束。请核对日志中的 peer/source 对应目标 Windows，并确认 Windows 也显示 Mac 联系人。\n';;
    3) printf '\n没有收到有效对端回应。请把日志交回 Agent 排查；先不要修改系统防火墙。\n';;
    *) printf '\n探针报错，退出码 %s，请把日志交回 Agent。\n' "$result";;
esac
printf '这不是聊天/文件功能或双向整体验收的通过证明。\n报告目录：%s\n' "$output"
exit "$result"
