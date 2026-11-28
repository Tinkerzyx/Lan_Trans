#!/bin/bash
set -euo pipefail
set -m
flavor=${1:-}; shift || true
case "$flavor" in
    fixed) identity_mode=fixed_test; display_name="LanTrans Mac TEST"; preflight=check-discovery.sh; binary=discovery/discovery-probe; report_prefix=lan-test;;
    machine) identity_mode=machine_uuid; display_name="LanTrans Mac REAL DEV"; preflight=check-macos-identity.sh; binary=macos-identity/real-identity-probe; report_prefix=identity-lan-test;;
    *) echo "Invalid launcher flavor" >&2; exit 2;;
esac
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
output="$root/build/$report_prefix-$(date +%Y%m%d-%H%M%S)-$$"
if ! mkdir -p "$output"; then printf '无法创建报告目录：%s，请将此错误交给 Agent。\n' "$output" >&2; exit 1; fi
target=''; port=2425; duration=90000; reason=startup_failed; result=1; child=''; target_response=0
phase=input; preflight_exit=not_started; probe_exit=not_started
finish() {
    code=$?
    trap - EXIT INT TERM HUP
    if [[ -n "$child" ]]; then
        kill -TERM -- "-$child" 2>/dev/null || true
        set +e; wait "$child" 2>/dev/null; child_result=$?; set -e
        if [[ "$phase" == probe ]]; then probe_exit=$child_result; else preflight_exit=$child_result; fi
    fi
    if [[ -f "$output/probe.log" ]] && grep -Eq '^(TEST target_response source=|RESULT .*target_response=1$)' "$output/probe.log"; then target_response=1; fi
    printf 'target=%s:%s\nduration_ms=%s\nreason=%s\nexit=%s\nidentity_mode=%s\nphase=%s\npreflight_exit=%s\nprobe_exit=%s\ntarget_response=%s\nwindows_contact=not_confirmed\ncommit=%s\n' \
        "$target" "$port" "$duration" "$reason" "$code" "$identity_mode" "$phase" "$preflight_exit" "$probe_exit" "$target_response" "$(git -C "$root" rev-parse HEAD 2>/dev/null || echo unknown)" > "$output/report.txt"
    case "$reason" in
        target_responded) printf '\n收到指定 Windows 目标的有效回应。请核对 Windows 联系人是否显示 %s，并保存截图。\n' "$display_name";;
        no_response) printf '\n未收到指定目标的有效回应，请将报告交给 Agent 排查，不要先改防火墙。\n';;
        cancelled) printf '\n测试已取消，不判定成功。\n';;
        invalid_input) printf '\n输入无效，请填写 Windows 启动器显示的单播 IPv4。\n';;
        *) printf '\n启动或测试失败，请将报告目录交给 Agent 排查。\n';;
    esac
    printf '退出 0 不代表双向整体验收通过；结束后离线可能只是探针正常退出。\n报告目录：%s\n' "$output"
    if [[ -t 0 ]]; then printf '\n按回车关闭此窗口。'; read -r reply || true; fi
}
cancel() { reason=cancelled; exit 130; }
trap finish EXIT
trap cancel INT TERM HUP
printf 'LanTrans 双机发现测试：Mac 开发探针 %s（身份模式 %s）\n请先在 Windows 双击 tools/Start-Lan-Test.cmd 并保持窗口运行。\n' "$display_name" "$identity_mode"
# Optional diagnostic arguments are for automated loopback checks. User defaults remain 2425/90 seconds.
if (( $# > 3 )); then reason=invalid_input; exit 2; fi
if (( $# )); then target=$1; else
    printf '请输入 Windows 的 Wi-Fi/以太网 IPv4（留空取消）：'
    if ! read -r target || [[ -z "$target" ]]; then cancel; fi
fi
port=${2:-2425}; duration=${3:-90000}
if [[ ! "$target" =~ ^([0-9]{1,3}\.){3}[0-9]{1,3}$ || ! "$port" =~ ^[0-9]{1,5}$ || ! "$duration" =~ ^[0-9]{1,6}$ ]]; then reason=invalid_input; exit 2; fi
IFS=. read -r a b c d <<< "$target"
for octet in "$a" "$b" "$c" "$d"; do
    if ((10#$octet > 255)); then reason=invalid_input; exit 2; fi
done
target="$((10#$a)).$((10#$b)).$((10#$c)).$((10#$d))"; port=$((10#$port)); duration=$((10#$duration))
if ((10#$a == 0 || 10#$a >= 224 || port < 1 || port > 65535 || duration < 1 || duration > 180000)); then reason=invalid_input; exit 2; fi
printf '正在自动准备探针和执行本机自检……\n'
# Background the preflight as well so cancel can stop only our own work.
phase=preflight
bash "$root/tools/$preflight" > "$output/preflight.log" 2>&1 & child=$!
if wait "$child"; then preflight_exit=0; child=''; else preflight_exit=$?; child=''; exit 1; fi
printf '开始向 %s:%s 定向测试，观察约 %s 秒。按 Ctrl+C 可取消。\n请在 Windows 联系人中确认 %s。\n' "$target" "$port" "$((duration/1000))" "$display_name"
phase=probe
"$root/build/$binary" --target "$target" "$port" "$duration" > "$output/probe.log" 2>&1 & child=$!
set +e
wait "$child"; result=$?; probe_exit=$result; child=''
set -e
cat "$output/probe.log"
case "$result" in
    0) if grep -q '^RESULT reason=deadline .*target_response=1$' "$output/probe.log"; then reason=target_responded; target_response=1; else reason=test_failed; result=1; fi;;
    3) reason=no_response;;
    130) reason=cancelled;;
    *) reason=test_failed;;
esac
exit "$result"
