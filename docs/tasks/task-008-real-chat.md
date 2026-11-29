# 任务 8：用户辅助真实 Windows/Mac 加密聊天验收

状态：**Windows 派发端已接收通过并归档（2026-11-29）。** 已审阅回执 `5ecf560`，接收本次当前 LAN/两设备的一次双向加密文本往返。证据及限制见文末，下方准备状态为历史记录，不扩展为正式产品或长期互通验收。

派发工具基线 `c48823e` 的 [双平台 CI 46233315447](https://github.com/Tinkerzyx/Lan_Trans/actions/runs/46233315447) 已全部通过，新增真实 Windows 公钥指纹检查 success；已由派发端通过 API 独立核实。无需等待补工具/协议或安装依赖，Mac 先准备并协助用户操作。

## 目标与现有输入

用户在真实局域网中，用现有 Windows 客户端与 Mac CHAT DEV 各发一条测试文本，核对联系人、首次公钥指纹、内容与传输回执。无需新协议、文件功能、正式 GUI、完整 Xcode 或重复创建环境。两个 Mac 回环/CI 不能代替实体观察。

Mac 入口：`tools/Start-Mac-Chat-Test.command`。Windows 新入口：`tools/Start-Windows-Chat-Test.cmd`，列出 IPv4、打开/提示现有客户端并显示本机公钥指纹。指纹工具仅向 127.0.0.1:2425 发 GETPUBKEY/AUTORETOPT，计算 PKCS#1 DER 公钥 SHA-256；不读取私钥、发送聊天或修改客户端配置，已经真实 Windows 引擎与独立 DER/SHA256 对照验证。

## Mac Agent 的准备

保留修改并同步，确认提交号、入口执行权限/LF/语法和构建可用，不安装已具备的依赖，不提前连接此前用户的 Windows IP。旧 TEST/REAL DEV 探针需结束，CHAT DEV 独占 Mac UDP 2425；如占用，指导用户在旧窗口退出，不杀无关进程、不启用端口共享掩盖。首次信任必须用户核对后输入 yes；继续遵守 Terminal 工具限制，不能自动接受或绕过拒绝。

准备完成后协助用户按下卡执行、读取本机报告。未发生的步骤明确待执行，不能把未观察原生 UI 写成已经成功或失败。

## 用户操作卡

1. 两台电脑同一普通 LAN、保持唤醒。Windows 双击 **tools/Start-Windows-Chat-Test.cmd**，保持 LanTrans 运行，记下 Wi-Fi/以太网 IPv4 和窗口的 64 位公钥 SHA-256 指纹。不要选 WSL/虚拟网卡。工具报错时保留错误交回 Windows Agent，无需自行编译或改防火墙。
2. Mac 双击 **tools/Start-Mac-Chat-Test.command**，填写上述 Windows IP。初次出现公钥指纹时，与 Windows 的 64 字符完整比对，相同才由用户输入 **yes**。不同时停止，不删除密钥或盲目接受新指纹。已固定同一公钥会直接 READY，记录是否首次确认。
3. Mac **READY** 后，Windows 找到 **LanTrans Mac CHAT DEV**（不是旧 TEST/REAL DEV 条目），发送 `WIN->MAC 任务8：你好 👋`。确认 Mac 显示同样内容，Windows 显示送达。
4. Mac 输入 `MAC->WIN 任务8：收到 👋`、回车。确认 Windows 同一联系人/会话收到同样文本，Mac 显示 **送达 #包号**；待发或超时不算送达。
5. 保存 Windows 会话截图或如实文字观察，以及 Mac 接收/送达观察和时间。Mac 输入 **/quit** 正常结束；保留本轮 `build/chat-test-*` 中 `launcher.txt`、`report.txt`、`build.log`。默认最多 10 分钟，未完成则如实记录。

无需用户编译或安装 Python。Mac report 的 windows_ui=not_observed 保持原样，用户反馈另存本机 user-observation.json，不伪装成自动视觉证据。

## 判定与回传

报告应 discovery/key_exchange/trust=1、verified_incoming>=1、correct_receipts>=1、exit=0，正常 /quit 结束（或文本往返已完成后的自然 deadline）；再结合用户确认双方内容正确且均送达，才能接收一次真实双向加密聊天。只有 READY/退出 0 不算成功。真实身份、公钥/指纹、目标 IP、正文和截图留本机；公开交接仅提交比较布尔值、计数/阶段、源提交、路径及观察来源。

超时、换钥、端口占用、权限、路由或取消时保留原错误/已有报告交派发端，不自动改防火墙/网络、覆盖删除存储、重置 Windows 密钥或降级明文“通过”。退出 130 与成功/失败分开记录。

## Mac 准备回执（2026-11-29，America/Los_Angeles）

从 `b5a6aff` 快进同步到 `43a725b`，工作区原先干净，规定开发/交接/操作卡已读取。`bash -n tools/Start-Mac-Chat-Test.command tools/build-macos-chat.sh` 退出 0；启动器执行权限和 LF 检查通过；`bash tools/build-macos-chat.sh production` 退出 0。`lsof -nP -iUDP:2425` 检查时无监听者（退出 1 表示无匹配），无需终止进程。原始记录留忽略目录 `build/macos-task8-43a725b/` 的 preparation.json、build.log、port-2425.txt。

未安装依赖、运行真实聊天、连接旧 Windows IP、创建/改变真实密钥或接受公钥。用户尚未反馈本轮两侧启动、完整指纹比较、READY、双方收到/送达，均待执行；没有本轮运行报告或用户观察可作成功证据。准备已完成，等待用户按上卡操作后读取新报告，用户观察另存本机 user-observation.json，不冒充自动 UI 证据。

Mac Agent 提交准备/运行步骤、用户观察原话摘要、两侧收到/送达、指纹匹配或已固定情况、报告计数、源提交和未覆盖范围。如果用户未操作，完成准备并明确交回等待用户，不声称测试执行过。本项只证明当前 LAN/当前两设备的一次文本往返，不扩展到系统重启/换网/睡眠、长期在线、完整身份认证、附件或正式产品。派发端接收后再推进下一任务。

## Mac 实机回传（2026-11-29，America/Los_Angeles）

本轮源提交 `179b78eb547dce4fac82a4c34410f48ed5f64317`。用户反馈先确认 READY，再确认“两边都正确接到信息”，随后明确确认“Windows 显示送达，指纹已完整核对一致”。据此记录：双方内容正确、Windows 送达显示确认、完整公钥指纹匹配且由用户接受首次信任。此为用户文字观察，不是 Agent 自动读取两端窗口。

本机读取 `build/chat-test-20261129-004247-98696/launcher.txt` 与 `report.txt`：launcher phase=chat/exit=0/source commit 相符；report reason=quit/exit=0，discovery=1、key_exchange=1、trust=1、verified_incoming=1、correct_receipts=2、pending=0、timeouts=0、conflicts=0、errors=0、duplicates=0、rejected=12。拒绝计数如实保留，未逐包归因，不据此虚构具体错误或规避问题；本次双向文本和回执均已完成。原始报告的 windows_ui=not_observed 保持不变，用户观察另存同目录 user-observation.json。

此前 `build/chat-test-20261129-004055-98589/` 也是 /quit/exit=0，但 discovery/key_exchange/trust/入站/回执均为 0，rejected=22；单独保留为未建立会话的先前尝试，不将退出 0 算为成功，不推测原因或覆盖其报告。最终判定依据是后一次完整报告与用户明确反馈。

按上方判定条件，本次当前 LAN/当前两设备的一次双向加密文本往返通过，回传供 Windows 派发端接收。真实身份、公钥/指纹值、IP、消息正文和任何截图均不提交 Git；公开回执只记录布尔结论、计数、源提交、本机路径和观察来源。未自动访问 Terminal/Windows UI，未重置密钥、改防火墙、降级明文或终止无关进程；不延伸到附件、长期在线、重启/换网/睡眠、完整设备认证或正式 Mac 产品。此次仅文档交接，不改运行代码/版本，不重复跑 CI。

## Windows 派发端接收（2026-11-29）

已快进同步 `179b78e` / `5ecf560`，核对后一次完整报告摘要与用户观察符合本项条件：指纹一致、双方内容正确、Windows 显示送达，Mac 验签入站 1/正确回执 2，发现/交换/信任均成功且正常 /quit、无待发/超时/冲突/系统错误。接收本次一次双向加密文本往返通过。原始目录在 Mac，本 Windows 端未直接读取，未独立操作两侧 UI；依据为 Mac 读取报告的回执和用户文字反馈，不伪称独立复现/截图验收。

旧尝试未 READY 的 /quit/0 不是成功；rejected=12/22 暂无逐包证据，不据此认定网络或协议缺陷已定位。派发端直接修正以后版本 READY 前 /quit 为 quit_before_ready/3，并补独立进程测试，旧报告不改。完整原因分类与受控重启恢复作为已派发任务 9，输入齐备、不重复要求用户搭环境或先手动测试。此次回传本身只有文档，无需重复构建；派发端小修的 CI 以其新运行提交为准。

该小修运行提交 `2b1ccc2` 的双平台 CI 46244784203 已全部 success，Mac 未就绪退出新测试和原有两平台回归通过。任务 8 按本次一次真实往返归档，任务 9 接续实现；不能用这轮 CI 倒推旧 rejected 的具体原因。
