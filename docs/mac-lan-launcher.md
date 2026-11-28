# 任务 4：Mac 用户测试入口与报告

用户文件为 `tools/Start-Mac-Lan-Test.command`（可执行、LF、UTF-8），在本机仓库双击后只需填写 Windows 网卡 IPv4。默认 UDP 2425，自动用已有 CLT 准备开发探针并运行自检，再观察 90 秒。无需用户自行编译、安装完整 Xcode 或新增库。启动器是终端脚本，不是正式 Mac 客户端。

## 观察与判定

手工探针名称为 `LanTrans Mac TEST`，使用任务 3 独立测试目标的固定身份，无生产身份覆盖参数。仅来自指定 IP **且指定端口** 的有效发现包可驱动手工状态并成为回应证据；其他来源计数但不更新本轮联系人。EXIT 不计首次有效回应，本机身份事件不计回应。结束时的 RESULT 为 deadline/cancelled，错误时为 error，并输出匹配目标、收到回应与否、实际来源、设备 ID、在线变化和收发/拒绝计数。

默认 90000 ms，最多 180000 ms，超出或无效参数拒绝；自动测试可传入短时间和系统分配端口，不碰 2425。独立 `--self-test` 仍为 950 ms 子进程与四秒父上限。手工参数为 `--target IPv4 port [duration_ms]`。

收到目标回应到期退出 0，无回应退出 3，取消退出 130；取消前即使收到回应也不改判成功。启动器同时核对退出码与 RESULT，保留 `target_response=1` 作为单项证据；`windows_contact=not_confirmed` 始终由报告明确标注，Windows 截图和界面确认不能由本机代码代替。正常退出发送 EXIT，之后离线不应误判成测试期间掉线。

## 启动器和取消

启动器先创建 `build/lan-test-日期时间-PID/`，始终生成 report.txt，编译/自检输出在 preflight.log，探针输出在 probe.log（相应阶段未开始时无对应文件）。无法创建目录会明确显示权限/路径错误，不能声称报告已保存。

留空/EOF 取消输入，Ctrl+C、TERM 或窗口 HUP 走取消路径；通过独立子进程组停止自己创建的工作，不关闭其他应用或进程。中文结论分为收到目标回应、无回应、取消、输入错误或启动/测试失败，提示报告目录、保留 Windows 截图并交给 Agent 排查。只有交互终端才停留等待回车，自动化调用不挂起。

报告字段：target、duration_ms、reason、exit（启动器）、phase、preflight_exit、probe_exit（未开始时 not_started）、target_response、windows_contact、commit。取消/错误仍保存已获得的单项回应证据，不写成整体成功。probe.log 包含来源、设备 ID、状态和计数；拒绝包前 16 个保留解码状态/类别及 raw_hex，后续只累积计数，无关来源日志也限前 16 个。旧 Windows `IP:` 扩展等不支持编码仍明确报 UNSUPPORTED，不降低 Windows 协商或把它当作成功。

## 自动检查与实际界面范围

`bash tools/check-lan-launcher.sh` 先编译运行原 UDP 自测，再使用已有 Python 3 标准库编排真实回环对端和子进程；Python 只用于开发测试，不是用户启动器运行依赖，未安装新依赖。测试来源为 `tests/discovery/LauncherTests.py`，不伪造成功日志。

覆盖指定目标回应、静默目标、有效无关来源、收到回应后取消、90 秒默认/180 秒上限配置、非法端口/超限时长/IPv4/注入字符串、输入取消、编译失败、报告退出码/分阶段结果。真实复制 tools/shared/tests 到含中文和空格的路径再执行，验证脚本及编译器路径引号。所有包仅访问自行创建的回环 socket/系统分配端口。正常与 ASan/UBSan 检查顺序执行，避免共用 build 产物互相覆盖；共享 v1/IPDict/状态/C11 回归继续运行。

实际 Finder 检查：用原生 UI 定位 tools 目录，Finder 显示该文件为“终端 Shell 脚本”，尝试双击后，工具对 Terminal 返回 `Computer Use is not allowed to use the app 'com.apple.Terminal' for safety reasons.`，无法观察或填写 Terminal 窗口，未绕过限制。**不能声明 Finder→Terminal 完整双击交互已验证**。已验证的是权限/LF、真实脚本执行、中文输入输出、含空格路径及自动化取消/报告路径；完整原生 Terminal 交互留作未覆盖项，真实 Windows/Mac 双机测试尚未发生。

## 给派发端的操作交付

派发端确认入口后，用户双击 `tools/Start-Mac-Lan-Test.command`，填写 Windows 启动器显示的 Wi-Fi/以太网 IPv4，准备完成后运行约 90 秒。保存整个 build/lan-test-*、Windows 联系人中 `LanTrans Mac TEST` 的截图与观察时间。判定卡见 `docs/real-machine-test.md`；没有要求用户执行开发命令、加密操作或环境安装。
