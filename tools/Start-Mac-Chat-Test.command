#!/bin/bash
set -euo pipefail
set -m
umask 077
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
output="$root/build/chat-test-$(date +%Y%m%d-%H%M%S)-$$"
if ! mkdir -p "$output"; then echo "CHAT DEV REPORT_WRITE_FAILED：无法创建报告目录。" >&2; exit 1; fi
result=1; phase=input; child=''; reason=startup_failed; error_code=none; last_success_phase=none
phase_start=$SECONDS; input_elapsed_s=0; build_elapsed_s=0; chat_elapsed_s=0
finish(){
 trap - EXIT INT TERM HUP
 if [[ -n "$child" ]]; then kill -TERM -- "-$child" 2>/dev/null || true; wait "$child" 2>/dev/null || true; fi
 case "$phase" in input) input_elapsed_s=$((SECONDS-phase_start));; build) build_elapsed_s=$((SECONDS-phase_start));; chat) chat_elapsed_s=$((SECONDS-phase_start));; esac
 if ! printf 'schema_version=2\nphase=%s\nexit=%s\ncommit=%s\nwindows_ui=not_observed\nreason=%s\nerror_code=%s\nlast_success_phase=%s\ninput_elapsed_s=%s\nbuild_elapsed_s=%s\nchat_elapsed_s=%s\n' "$phase" "$result" "$(git -C "$root" rev-parse HEAD 2>/dev/null || echo unknown)" "$reason" "$error_code" "$last_success_phase" "$input_elapsed_s" "$build_elapsed_s" "$chat_elapsed_s" > "$output/launcher.txt"; then
  echo "CHAT DEV REPORT_WRITE_FAILED：无法保存启动器报告。" >&2; exit 1
 fi
 printf '\n报告目录：%s\n' "$output"
 if [[ -t 0 ]]; then printf '按回车关闭窗口。'; read -r reply || true; fi
}
trap finish EXIT
trap 'reason=cancelled; error_code=cancelled; result=130; exit 130' INT TERM HUP
printf 'LanTrans Mac CHAT DEV：请保持 Windows LanTrans 运行。\n首次使用需核对公钥指纹并明确输入 yes；/quit 退出。\n请输入 Windows Wi-Fi/以太网 IPv4（留空取消）：'
if ! read -r target || [[ -z "$target" ]]; then reason=input_cancelled; result=130; exit 130; fi
if [[ ! "$target" =~ ^([0-9]{1,3}\.){3}[0-9]{1,3}$ ]]; then reason=input_invalid; error_code=input_ipv4_invalid; result=2; exit 2; fi
IFS=. read -r a b c d <<< "$target"
for octet in "$a" "$b" "$c" "$d"; do if ((10#$octet>255)); then reason=input_invalid; error_code=input_ipv4_invalid; result=2; exit 2; fi; done
if ((10#$a==0||10#$a>=224)); then reason=input_invalid; error_code=input_ipv4_invalid; result=2; exit 2; fi
target="$((10#$a)).$((10#$b)).$((10#$c)).$((10#$d))"
input_elapsed_s=$((SECONDS-phase_start)); last_success_phase=input; phase_start=$SECONDS
phase=build
printf '正在自动构建聊天开发入口……\n'
bash "$root/tools/build-macos-chat.sh" > "$output/build.log" 2>&1 & child=$!
if wait "$child"; then child=''; else child=''; reason=build_failed; error_code=build_failed; result=1; exit 1; fi
build_elapsed_s=$((SECONDS-phase_start)); last_success_phase=build; phase_start=$SECONDS
phase=chat
set +m
# Foreground preserves genuine terminal input/confirmation and Ctrl+C.
set +e
"$root/build/chat/chat-dev" "$target" 600000 "$output/report.txt"
result=$?
case "$result" in 0) reason=program_finished; last_success_phase=chat;; 3) reason=program_incomplete;; 130) reason=cancelled;; *) reason=program_failed; error_code=program_failed;; esac
set -e
exit "$result"
