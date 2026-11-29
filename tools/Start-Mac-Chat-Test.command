#!/bin/bash
set -euo pipefail
set -m
umask 077
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
output="$root/build/chat-test-$(date +%Y%m%d-%H%M%S)-$$"
mkdir -p "$output"
result=1; phase=input; child=''
finish(){
 trap - EXIT INT TERM HUP
 if [[ -n "$child" ]]; then kill -TERM -- "-$child" 2>/dev/null || true; wait "$child" 2>/dev/null || true; fi
 printf 'phase=%s\nexit=%s\ncommit=%s\nwindows_ui=not_observed\n' "$phase" "$result" "$(git -C "$root" rev-parse HEAD 2>/dev/null || echo unknown)" > "$output/launcher.txt"
 printf '\n报告目录：%s\n' "$output"
 if [[ -t 0 ]]; then printf '按回车关闭窗口。'; read -r reply || true; fi
}
trap finish EXIT
trap 'result=130; exit 130' INT TERM HUP
printf 'LanTrans Mac CHAT DEV：请保持 Windows LanTrans 运行。\n首次使用需核对公钥指纹并明确输入 yes；/quit 退出。\n请输入 Windows Wi-Fi/以太网 IPv4（留空取消）：'
if ! read -r target || [[ -z "$target" ]]; then result=130; exit 130; fi
if [[ ! "$target" =~ ^([0-9]{1,3}\.){3}[0-9]{1,3}$ ]]; then result=2; exit 2; fi
IFS=. read -r a b c d <<< "$target"
for octet in "$a" "$b" "$c" "$d"; do if ((10#$octet>255)); then result=2; exit 2; fi; done
if ((10#$a==0||10#$a>=224)); then result=2; exit 2; fi
target="$((10#$a)).$((10#$b)).$((10#$c)).$((10#$d))"
phase=build
printf '正在自动构建聊天开发入口……\n'
bash "$root/tools/build-macos-chat.sh" > "$output/build.log" 2>&1 & child=$!
if wait "$child"; then child=''; else child=''; result=1; exit 1; fi
phase=chat
set +m
# Foreground preserves genuine terminal input/confirmation and Ctrl+C.
set +e
"$root/build/chat/chat-dev" "$target" 600000 "$output/report.txt"
result=$?
set -e
exit "$result"
