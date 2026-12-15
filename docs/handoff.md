# 双端开发交接

## 已确认的产品安排

- 仓库为 `https://github.com/Tinkerzyx/Lan_Trans`，共同主线为 `main`。
- 当前产品版本由 `VERSION.txt` 提供，平台搭建不升版。
- 首个 Mac 目标为 Apple Silicon，先做发现、聊天、文件/文件夹和图片互传，打印后续补齐。
- 保留现有 Windows WPF 与 Win7 客户端，先完成平台基线，再逐模块迁移通信核心。
- `upstream/ipmsg-master/` 是已应用 LanTrans 修改的源码；保留它和许可证。

## 当前工作

**最新派发基线验证完成（2026-11-29）：任务 9 接收通过，任务 10 原生图形应用可直接开工。** 已通过 API 核实 `b11e68bb229b4aefdbfb56f6bc40aec4fc50f6bf` 的 [双平台 CI 46264945488](https://github.com/Tinkerzyx/Lan_Trans/actions/runs/46264945488) completed/success，两平台全部检查 success，证据 build/task10-dispatch-ci.json。本机最终 tests/export-crypto.ps1 默认入口退出 0，真实 ShareInfo 六场景和独立 Python 文件元数据解析成功，原密码学/能力/独立对端回归通过，日志 build/task10-windows-final.log。

这是 GUI 实现的稳定基线和文件参考准备，不是已完成 Mac 窗口或文件体传输。Mac 接续最高优先级任务 10，下一回传须提供真实 LanTrans.app/zip 位置及实际窗口观察或明确未测边界；用户本轮无需重跑终端。图形聊天交付后在同一 app 接文件/目录/图片，打印后置。此处接续只补文档证据，skip ci，不改版本/产品源码。

**最新接收/派发（Windows，2026-11-29）：任务 9 通过，用户要求界面优先，当前最高优先级任务 10。** 已同步 `5d0ebe1` / `845e877` 并审阅兼容 ReceiveEx、阶段/计数/报告/输入和存储固定错误。本机 portable/MSVC/C11 与真实原生现代聊天对照均退出 0，日志 build/task9-windows-acceptance.log、task9-windows-chat-acceptance.log；经 API 独立核实精确实现 SHA 的 CI 46262718051 completed/success，两平台全部通过。Mac 本机/sanitizer 依据回执，不冒称新实体恢复重测。

任务 10 见 `docs/tasks/task-010-macos-gui.md`，路线见 `docs/product-roadmap.md`。直接交付 Finder 双击的 SwiftUI LanTrans.app、真实聊天与复用的后台 session/C ABI，保持身份/密钥/信任；文件、目录、图片后续接同一窗口。此条替代历史“等附件完成后做 UI”的顺序，不继续以终端诊断微调为主要交付。

Windows 同期已交六组真实 ShareInfo EncodeMsg/两种解析构造器的附件元数据参考与独立 Python 核对：tests/protocol/file-offer-reference.* 和 FileOfferReference.h，覆盖空/中文/64 位尺寸/图片意图/目录/多附件。仅合成元数据，无用户文件/磁盘传输或网络，不宣称文件体已互传；不阻塞任务 10，后续文件任务仍需加密 offer/TCP/实际流对照。生成/核验复用 tests/export-crypto.ps1 及 ExportCrypto files-generate/files-verify，日志 build/task10-windows-references.log；新参考代码/CI 最终结果接续记录。产品源码/版本/官方图标不改。

**派发基线最终验证完成（2026-11-29）：任务 8 已接收、任务 9 可直接实施。** `2b1ccc2279d54babd08d2454d7c3bc315d81f2c5` 的 [双平台 CI 46244784203](https://github.com/Tinkerzyx/Lan_Trans/actions/runs/46244784203) 已经 API 独立核实 completed/success，两个任务全部检查成功，证据 build/task9-dispatch-ci.json。Mac 实际运行未 READY /quit 新进程回归，返回 quit_before_ready/3；原状态/信任/密钥/聊天/启动器回归及 Windows 产品/协议/指纹/MSVC/C11 通过。派发端 Windows 本机仅检查 Python UTF-8 语法和 diff，Mac 行为由普通 CI 验证，不冒称另跑本机或 sanitizer。

本次接续记录仅文档，skip ci、不升版；任务 9 不需等待额外输入或用户手动测试。此前旧报告 /quit/0 和未归因 rejected=12/22 继续原样留存，此小修不代表旧拒绝原因已经定位。

**当前派发（Windows，2026-11-29）：任务 8 真机回执 `5ecf560` 已接收通过，下一独立任务 9 为聊天阶段诊断与重启恢复。** 一次当前 LAN/两设备双向加密文本往返成立：用户确认指纹一致、两侧内容正确和 Windows 送达，Mac 报告摘要验签入站 1/正确回执 2、正常退出，待发/超时/冲突/系统错误均 0。原始日志/用户观察留 Mac，本派发端未直接读取或独立复现 UI，接收依据见任务 8 文末，不扩大到长期/重启/换网或附件。

成功轮 rejected=12 和旧未就绪尝试 rejected=22 仍未逐包归因，先前失败单独保留，不猜测。派发端已直接修正新版本 READY 前 /quit：reason=quit_before_ready、exit=3，并加自有回环进程断言；正常已就绪退出和取消语义保留，旧报告不改。该小改等待本次提交 CI，最终结果接续记录；不声称 Windows 本机运行 Mac API。

任务 9 输入已齐备，Mac Agent 按 `docs/tasks/task-009-chat-diagnostics.md` 实现阶段/原因计数和有界诊断、状态命令、空行/超长行恢复及持久信任下的受控重启/对端恢复，先交代码/自动检查。用户无需重复本轮聊天或搭环境；完成这一轮后推进单文件协议/互传，再接目录/图片/正式 UI。此条为当前执行状态，下方历史记录不覆盖本条。产品版本不变。

**任务 8 实机回传（2026-11-29，America/Los_Angeles）：本次真实双向文本往返满足验收条件，待 Windows 派发端接收。** 源提交 `179b78e`；用户文字确认双方内容正确、Windows 显示送达及完整指纹核对一致。本机 `build/chat-test-20261129-004247-98696/` 的 launcher/report 显示正常 /quit、exit=0，发现/交换/信任各 1，已验签入站 1、正确回执 2、待发/超时/冲突/系统错误均 0、重复 0、拒绝 12（未逐包归因）。此前 `chat-test-20261129-004055-98589` 未建立会话的退出记录独立保留，不算成功。详见任务 8 最终回传；用户反馈另存成功报告目录的 user-observation.json，windows_ui=not_observed 原值不变。真实身份/指纹/IP/正文不进入 Git。范围仅本次 LAN/两设备文本往返，不包含长期/重启/换网/附件或正式产品；无运行代码/版本改动，本次回执 skip ci。下方准备记录为历史状态。

**任务 8 Mac 准备回传（2026-11-29，America/Los_Angeles）：同步至 `43a725b`，准备完成，等待用户辅助真实聊天。** 启动器执行权限/LF、bash 语法和 production 构建通过（退出 0）；UDP 2425 检查无监听者，未终止进程。证据留 `build/macos-task8-43a725b/`，详见任务 8 准备回执。未连接旧目标、接受公钥或创建真实密钥；两侧启动/指纹比较/READY/收到与送达未观察，不预填成功。用户按任务卡操作后再读取报告并另存用户观察，由派发端接收。本次仅文档回传，无运行代码修改，不重复触发 CI。

**最终代码接收与派发工具验证完成（2026-11-29）：任务 7 代码通过，任务 8 真实双机聊天可执行、尚未实际运行。** 已 API 独立核实 `c48823e6f0a0c3779101befda70f9e66db005cab` 的 [CI 46233315447](https://github.com/Tinkerzyx/Lan_Trans/actions/runs/46233315447) completed/success，两平台全部检查成功，新增本机指纹检查实际 success，证据 build/task8-ci-final.json。原 Chat/存储/启动器、Windows 全产品及真实现代聊天/参考/MSVC/C11 保持通过。

本机指纹正反例检查日志 build/task8-windows-fingerprint-final.log、旧/新启动器 InfoOnly 检查 build/task8-start-discovery-info.log、task8-start-chat-info.log 均成功；本轮不改 app/core/win7/upstream、图标或 VERSION.txt，不升版。用户接续按任务 8 双击 Windows/Mac 入口、核对指纹、双方各发一条文本、保存报告；Mac Agent 协助记录真实观察，不预填结果。本次接续提交只补证据/判定说明，skip ci，不代表再次运行代码测试。

**最新接收/派发（Windows，2026-11-29）：任务 7 代码与自动检查通过；当前执行任务 8，真实双机聊天验收，尚未操作。** 已同步并审阅 `b842a87` / `b5a6aff`，API 独立核实 CI 46231840247 精确实现 SHA、completed/success、两平台成功。本机 portable 运行回归/Chat MSVC C++17/C11 编译及实际 Windows `ipdict_chat_pair.py` 均退出 0，日志为 build/task7-windows-portable.log、task7-windows-chat-acceptance.log。Mac 本机/sanitizer 依据回执，不冒称 Windows 执行 Mac 交互。

Windows 侧补齐首次信任的实际核对工具：`Start-Windows-Chat-Test.cmd` 复用原启动器的 Chat 分支，列出 IPv4、打开/提示客户端，再由 `Get-Local-Chat-Fingerprint.ps1` 向本机监听端口请求公开公钥（AUTORETOPT、回环临时 socket、限时），计算与 Mac 相同 PKCS#1 DER SHA256。不读私钥、不改配置、不关其他进程；原发现入口默认语义保留。`tests/local_key_fingerprint.py` 已用真实 Windows 引擎与独立 DER/SHA256 检查一致，沉默/错来源/坏公钥无输出，日志 build/task8-windows-fingerprint-final.log；新检查已加入 Windows CI，本提交的最终 CI 另行接续记录。

任务 8 入口为 `docs/tasks/task-008-real-chat.md`：Mac Agent 先同步/只读准备，用户分别双击 Windows/Mac 入口，实际核对指纹并确认、各发一条文本，保存本机报告和两端观察；未执行时不写为成功。没有待补的协议/依赖输入，无需安装新环境、打印/附件或正式 GUI。真实身份/公钥/IP/正文/截图留本机，公开回执仅摘要。下方历史派发以本条最新状态为准。

**最终接收/当前派发（2026-11-29）：任务 6 已通过并归档，任务 7 可直接执行。** 已独立核实 `aff2cb6c5d9b72b050efd7ce28e8bbd4ab0333de` 的 [双平台 CI 46227820881](https://github.com/Tinkerzyx/Lan_Trans/actions/runs/46227820881) completed/success，两平台全部检查 success。覆盖 EC 完整能力的 Mac Verify/Open 及范围/篡改检查、Windows 真实引擎对各参考的验收、实际现代聊天协商/双向加密文本/去重/重试/回执，原有产品及共享/身份/启动器回归保持通过。摘要 build/task6-ci-final.json，本机最终 build/task6-windows-final.log、task6-windows-portable-final.log、task7-windows-chat-reference.log 均成功。Mac 原 sanitizer 依据回执，新小改由普通 CI 验证，不冒称派发端执行 Mac 本机检查。

执行入口：`docs/macos-agent-task.md` → `docs/tasks/task-007-chat-dev.md`。任务 7 输入齐备，无需等 Windows 补材料；先实现独立 CHAT DEV 会话与用户终端入口并回传审阅，之后再邀请用户做一次真实双向聊天。当前用户无需操作。本条为最新状态，下方“修正 CI 待确认”等为历史记录；本次仅状态/文档澄清，skip ci，无版本变动。

**最新 Windows 审阅与派发（2026-11-29）：任务 6 回执 `fa8cb33` 已接收审阅，下一独立任务 7 的输入已备齐。** 本机实际 Windows 方法接受 Mac 快照、独立 Python 验证通过，MSVC/C11 共享回归通过；原实现 `b3d99b5` 的双平台 CI 46225331151 已经 API 独立核实 success。Mac 本机/sanitizer 依据回执，不冒称 Windows 实机运行。

审阅发现 EC 固定值误拒绝真实 Windows 完整能力，已修正为认证后的 uint32 声明，EF 严格套件/可信公钥/签名要求保持。新生成四组完整 Windows 能力参考（原输入未改），加入 Mac Verify/Open 与 EC 篡改/范围检查，最终修正 CI 待本提交触发并接续记录。日志见 build/task6-windows-external.log、task6-windows-portable.log、task6-windows-fixed.log。

Windows 另已完成 `python tests/ipdict_chat_pair.py` 的实际原生引擎对照：v1 公钥协商、双向签名/加密 IPDict 文本、重复收包去重、故意丢首回执后的同包重传及正确回执结束发送，退出 0，日志为 build/task7-windows-chat-reference.log。此为自建回环/临时端口，不是实体跨机。任务 7 可按 `docs/tasks/task-007-chat-dev.md` 和 `docs/ipdict-chat-contract.md` 直接实现持久开发密钥、首次信任、共享会话和可双击的 Mac CHAT DEV 终端入口；本轮用户无需操作。上述为当前状态，下方历史派发/等待记录按历史保留。

**当前派发（Windows，2026-11-29）：任务 6，IPDict 签名与加密离线实现，输入已交齐。** 用户要求对派发端已明确的工作直接推进，本轮已完成 Windows 参考工具、固定样本/拒绝语料及独立密码学验证，不再以“待下一阶段准备”停留。见 `docs/tasks/task-006-ipdict-crypto.md` 和 `tests/protocol/crypto-reference.md`；本条取代下方历史的“没有新任务/等待 Windows 输入”状态。

本机直接编译当前 MsgMng::SignIPDict/CheckVerifyIPDict/EncIPDict/DecIPDict 与上游 AES（不复制改写函数），生成四组双向空/中文二进制样本，固定签名覆盖帧及随机封装，七组 CTR 长度/跨进位/分片向量；独立 Python 验签/解密和十七组失败语料通过。还用独立 Python 新生成的签名/随机封装验证 Windows 反向接收入口。实际命令为 `tests/export-crypto.ps1 -UpdateFixtures -Python build/test-python/Scripts/python.exe`、随后不带 UpdateFixtures 的固定回归，以及 `-ExternalVectors build/crypto-reference/python-peer.txt`。日志位于 build/crypto-reference-build.log、crypto-reference-check.log、crypto-reference-peer-check.log；细节及最终 CI 结果接续记录，不提前声称未完成的云端检查成功。

新工程只在 build/crypto-reference 输出，单独固定测试设备身份，使用全公开合成测试密钥，无用户/生产密钥；只构造框架/配置并绑定回环临时 UDP，不发包、不读取写入用户设置、不启动正式应用。未改 Windows 产品源码、身份、能力协商、官方图标或 VERSION.txt，不升版。Mac 下一步直接实现并返回自己生成的同格式测试文件，Windows 已有反向验收入口；用户本轮无需操作。

首轮 CI 46195049559：Mac 全部 success；Windows 在原有 integration.py 的首个 file-offer 附件位断言失败，新参考步骤尚未执行。检查发现原测试仅按 SENDMSG 模式取下一包，已确认送达的前一消息仍可能有重传在 UDP 队列中。现改为按 SEND/IMAGE API 返回的 packet 关联全部发出消息，保留原附件/正文/加密断言；不通过只匹配附件位来隐藏产品错误。新增真实回环队列复现同时确认：旧包被略过，请求包本身若无附件位仍会返回并被原断言捕获。首次 CI 没记录该报文包号/正文，故不把其具体内容写为已证实。修复后本机实际 integration.py 通过（build/integration-packet-match.log），最终回归/云端结果接续记录。

**最终验证已完成：** 运行提交 `5ecfcde7e7c15b43844f6a4978aca4075c514459`（参考实现 `b52c981` 加收包匹配修复）的 [双平台 CI 46195599614](https://github.com/Tinkerzyx/Lan_Trans/actions/runs/46195599614) completed/success，两任务及全部步骤通过。已从 Windows job 日志核实队列关联复现、实际引擎参考、四组双向签名/封装、七组 CTR、十七组拒绝样本及独立 Python 新报文反向接收都实际执行成功；既有完整产品/附件/共享 C11 回归与 Mac 全套检查通过。证据摘要为 build/crypto-reference/ci-result.json。本机最终默认入口日志为 build/crypto-reference-final.log，集成回归含队列复现为 build/integration-packet-match-final.log，均退出 0。任务 6 现在可直接执行，输入/工具/CI 已齐备，不需要用户操作；此后的状态记录提交仅文档，skip ci，不替代上述运行代码的检查。

**最新接收（Windows，2026-11-29）：任务 5 全部约定范围已通过并归档。** 已快进同步真机回执 `03e1ece`，接受两轮各 90 秒自然到期、指定目标有效回应、退出 0、身份/目标一致且非旧固定 TEST 的报告摘要，以及用户 Windows“同一个”联系人观察。原始日志/比较 JSON 在 Mac 本机，派发端未直接读取，Windows 截图未归档，不声称独立复现或视觉自动验收。仅文档变化，diff 检查通过，不重复构建/CI、不升版。此前各条状态保留为历史，当前执行状态以本条为准。

**后续：** Windows 先准备现有引擎聊天签名/加密封装的参考向量及说明，再独立派发 Mac 任务。当前没有新 Mac 执行任务，用户也无需重复操作。系统重启/睡眠/换网/广播、聊天/附件及正式 GUI 不在此次真机通过范围；详情见任务 5 文末。

**Windows 最新接收（2026-11-29）：任务 5 代码/自动检查通过，可进行用户两次真实身份配对。** 已审阅 `0a0491b` / `b43b626`，本机 portable MSVC/C11 回归退出 0，独立重算两个 SHA-256 固定向量及 57 字节材料一致，shell/Python 语法和 diff 检查通过；经 GitHub API 核实实现对应 CI 46191085009 双平台/全部步骤 success。未在 Windows 编译运行 IOKit 模块；Mac 本机与 sanitizer 按回执接收。产品代码/版本未改，本次接收亦不升版。详情在任务 5 文末。

**最新真机回传（Mac，2026-11-28）：任务 5 两次用户辅助真实身份配对通过。** 已同步 `d701cef`，运行前无活动探针，新入口可执行/LF/语法正确。用户亲自运行新 REAL DEV 入口两次，报告为 `build/identity-lan-test-20261128-133235-82192/` 与 `build/identity-lan-test-20261128-133702-82327/`：machine_uuid、90000 ms、preflight/probe/launcher 均 0、自然 deadline、指定目标回应成功；两轮发送/接收 25/30 与 25/31，invalid/unsupported/unrelated 均 0。tokens_equal/same_target/not_fixed_test_identity 均 true，用户文字确认 Windows 同一联系人，未归档截图。原始身份和目标信息留本机，比较结果在 `build/task5-user-pair-d701cef/comparison-final.json`，用户观察另存且不改写脚本 windows_contact 字段。完整证据见任务 5 文末；仅文档回执，交回 Windows 接收，不启动聊天/新协议开发。

**当前任务 5 状态（Mac，2026-11-28）：实现与自动检查已交付，待 Windows 派发端审阅接收。** 实现 `0a0491b`，正常/ASan/UBSan/C11、两个独立进程真实身份比较和新入口本机回环均通过，双平台 CI 全部成功。原固定 TEST 语义、Windows 身份/协商/版本保持不变，无依赖增量。真实 Windows 两次启动配对尚未进行，待派发端审阅后安排。完整回执见 `docs/tasks/task-005-macos-identity.md`，此前各轮记录保留。

机器级身份提供器、独立开发入口和自动检查现已交付并接收，用户接续参与两次启动配对。Windows 后续另行交付聊天签名/加密封装参考向量，本任务不依赖该输入。广播、聊天、附件和正式 GUI 尚未验收。

首次用户辅助真机定向发现已通过（2026-11-28）：用户实际运行 Mac 启动器并输入 Windows 目标，确认 Windows 联系人出现本机账号且所示地址与 Mac en0 一致。`build/lan-test-20261128-124825-78520/` 的最终报告为 duration_ms=90000、reason=target_responded、preflight_exit/probe_exit/exit=0、target_response=1；probe 自然到期，来源匹配指定目标，发送 25 包、接收 30 包，invalid/unsupported/unrelated 均 0。源码 `31e5aa2`，原始报告的 windows_contact=not_confirmed 保持不变，用户文字观察单独存入本机 user-observation.json，未伪装成自动读取 Windows 界面；尚无 Agent 归档的 Windows 截图。私有 IP/设备 ID/原始日志均留本机，不提交源码。此次仅确认双向定向发现，不代表广播、聊天/文件、生产身份或正式 Mac 产品完成；Terminal UI 仍未由自动化直接观察。

用户辅助真机试运行记录（2026-11-28）：已快进同步到 `b73e6dd`，新版 `bash tools/check-lan-launcher.sh` 在 Mac 退出 0（含新增端口上限断言）。收到用户指定目标后，使用命令执行工具运行同一 `.command`，默认端口 2425、计划 90000 ms；preflight_exit=0，probe/launcher 均退出 1，实际 sendto 报 `No route to host`，未取得有效回应，未完成 90 秒观察。报告在本机 `build/lan-test-20261128-124524-78361/`，工作日志在 `build/macos-real-machine-b73e6dd/`。路由/网卡/邻居只读检查显示目标与本机同网段、存在 en0 路由与邻居记录，单次 ping 也报同一错误并退出 2；不能据此确定具体权限或网络原因。未改网络/防火墙，原始 IP/MAC/设备信息不提交源码。用户的 Finder→Terminal 原生操作与 Windows 联系人观察仍待确认，没有将“尚未操作/未确认”写成双端失败结论。

最新审阅（2026-11-29）：任务 4 的实现 `6b65ed6`、回执 `976fd64` 已由 Windows 派发端审阅。对应双平台 CI 已核实全通过，脚本/目标来源判定/取消/报告的自动化可接受；完整 Finder→Terminal 原生交互仍未确认，可进入用户辅助首次试运行，不能宣告双机互通或 GUI 全覆盖。另补齐启动器非法端口上限，并验证 0/65536/99999 在编译/网络前退出 2，新增自动化断言；新补丁完整 Mac 检查以随后 CI 为准。详见任务 4 文档末尾，操作入口见 `docs/real-machine-test.md`。

**当前派发：任务 4，Mac 实现与自动化验证已交付，待派发端确认。** 实现 `6b65ed6` 默认 90 秒、最多 180 秒，指定目标回应/取消/报告及正常/C11/UDP/ASan/UBSan 均通过，双平台 CI 全部成功。完整 Finder→Terminal 交互因工具禁止访问 Terminal 未确认，用户真实双机测试未发生。详见 `docs/tasks/task-004-user-lan-test.md`，本条替代下文历史状态；操作卡为 `docs/real-machine-test.md`，原始日志保持本机 build，不自动上传设备资料。

任务 3 最新状态（2026-11-28）：Mac 实现与本轮验收已完成，交回 Windows 派发端。输入 `main` / `10eacfb`，最终运行代码 `86e7e04`；共享发现状态、v1/IPDict 语义与独立 Mac UDP 探针的本机正常、C11、假时钟、实际回环和 sanitizer 检查均通过，双平台 CI 全部成功。无依赖缺项或未解决失败，未改变 Windows 产品代码或版本，不声明跨实体 Windows/Mac 已互通。

当前派发状态：**任务 3 已通过 Windows 接收验收并归档（2026-11-29）。** 已审查 `86e7e04` / `d841ab9`；本机 `tools/check-portable.ps1` 和 `tests/export-ipdict.ps1` 均退出 0，v1/IPDict/发现模块/C11 及上游字节核对通过。已核实双平台 CI 46179934242 全部成功，包含实际 Mac UDP 回环步骤。完整结论见 `docs/tasks/task-003-discovery.md` 的 Windows 验收节。任务 4 尚未派发，下一阶段需先用 Windows 实际发现报文进行定向配对兼容性验证，不能将同机回环等同于跨实体互通。

任务 2 归档状态：“IPDict 无加密基础编解码”已通过 Windows 派发端验收，范围为实现 `7494a95` 至回传 `92d4718`。MSVC 严格编译、八组上游参考对照和真正的 C11 调用测试均通过，未发现本轮范围内的阻塞问题。签名/加密、附件目录流及真实网络互通仍未完成，不能将本次验收视为产品互通验收。

Windows 基线与 Mac 工具链探针已入库。共享引擎已有 v1、无加密 IPDict、发现状态与语义模块，并有独立 Mac 开发 UDP 探针；尚未实现生产 Mac 网络客户端、签名/加密封装或可用的 Mac 产品。

Mac 工具链探针位于 `tests/toolchain/`，只是测试夹具，不能作为已实现的 Mac 客户端或通信引擎汇报。

## 验证记录

2026-11-29，在 Windows 11 上，从 Git 暂存源码导出的全新目录 `build/source-baseline-e020553c/` 完整执行 `tools/check-windows.ps1`，使用独立的 Python 3.13 环境和 `tests/requirements.txt` 对应依赖，退出码为 0。

已通过完整构建、版本十进制进位、EXE/DLL 版本一致、官方七帧图标与内嵌资源，以及 integration、lifecycle、instances、settings_policy、discovery、file-pair、image-pair 回归。包括 RSA-2048/AES-256 双向加解密与 SHA-256 签名、中文目录/空文件/空目录、离线队列重启恢复、真实双引擎双向文件/图片传输、缺失/锁定源文件与 TCP 拒绝失败反馈。日志位于本机被忽略的 `build/platform-baseline-windows.log`。

代码提交 `77de43c` 的 [双平台 CI](https://github.com/Tinkerzyx/Lan_Trans/actions/runs/46166817636) 已全部通过：Windows 完整构建和核心回归，以及 macOS arm64 工具链、Swift/C++ C ABI、中文与表情 UTF-8 保持、内存释放检查。Windows 便携构建已保存为该次运行的 artifact，保留 7 天。Mac 云端实测环境为 macOS 15.8.2、Xcode 16.4、Swift 6.1.2；这不是产品最低系统版本声明。

`bash -n tools/check-macos.sh` 和新增 PowerShell 入口语法检查也已通过。Mac 实机尚未检查；现阶段尚未执行 WPF 交互、Win7 实机、安装更新或实体打印机验收。

已清空上游 `cfg.cpp` 保留的默认转发 Webhook 地址。LanTrans 的转发仍保持禁用；此变更后重新构建，并通过 `tests/settings_policy.py` 及 `tests/branding.ps1`，未改变网络协议。

共用 `build/windows-sdk.ps1` 对完整的数字版本 SDK 按版本排序，避免旧脚本把 `wdf` 当作 SDK 版本；现代版、安装器、Win7 和相关测试入口均使用它。本机已通过 SDK 选择回归、PowerShell 语法检查、现代版和 Win7 原生版重建，以及 `tests/win7-bridge.ps1` 的真实引擎生命周期、UTF-8 XML、身份和错误处理回归；SDK 选择也已在上述 Windows CI 中通过。

C# 文件互传测试宿主的父子进程现已显式设置无 BOM UTF-8，避免 `Process.StandardInput` 写入 `EF BB BF` 后破坏 XML 控制行；该行为已用隔离程序复现。本机和云端真实双引擎的双向 1/3/5 文件、混合中文目录、源文件缺失/锁定/恢复及 TCP 拒绝回归均已通过。此修复不改变产品通信协议。

## Mac 实机接续检查（2026-11-28，America/Los_Angeles）

- 工作目录：`/Users/max/Developer/LanTrans`；分支 `main`；检查源码提交 `ac88d9f1d302459c1985d4009a42a0b34ceb0507`；产品版本 `0.3.4`，本轮不升版。
- 已从指定 GitHub 仓库克隆，并读取 `AGENTS.md`、本文件、`docs/development.md` 与 `docs/architecture.md`。GitHub 直连超时后，使用本机已有代理成功克隆：`git -c http.proxy=http://127.0.0.1:7890 clone https://github.com/Tinkerzyx/Lan_Trans.git .`；未修改全局 Git 代理。
- 实机：macOS 27.0（26A8425），原生 `arm64`。`xcode-select --print-path` 返回 `/Library/Developer/CommandLineTools`，`/Applications` 下未发现 Xcode 应用。Apple Clang 21.0.0，Swift 6.4.2。
- 正式命令 `bash tools/check-macos.sh` **失败，退出码 1**：`xcodebuild -version` 要求完整 Xcode，当前仅有 Command Line Tools。日志：`build/platform-baseline-macos.log`。未降低脚本要求，未将此次检查记为完整基线通过。
- 补充检查使用现有 CLT 单独执行：

```bash
mkdir -p build/macos-toolchain
xcrun clang++ -std=c++17 -Wall -Wextra -Werror -c tests/toolchain/BridgeProbe.cpp -o build/macos-toolchain/BridgeProbe.o
xcrun swiftc -warnings-as-errors -import-objc-header tests/toolchain/BridgeProbe.h tests/toolchain/main.swift build/macos-toolchain/BridgeProbe.o -Xlinker -lc++ -o build/macos-toolchain/bridge-probe
build/macos-toolchain/bridge-probe
```

以上编译、链接、运行退出码为 0，探针报告 `PASS Swift -> C ABI -> C++ -> Swift: LanTrans 中文互传 👋 / UTF-8`；覆盖 UTF-8 字节和库内存释放。日志：`build/macos-clt-bridge.log`。这不是完整 Xcode 基线，也不是 Mac 产品。

本轮没有修改 Windows 引擎、网络协议或生产身份。未执行 Windows 回归、Mac GUI、跨实体机器发现/聊天/文件/文件夹/图片传输、打印或签名公证。仓库尚无共享通信引擎和 Mac 应用工程，Windows 的 WPF/.NET Framework 界面与依赖 Win32 隐藏窗口、注册表和密码学接口的现有核心不能直接作为 Mac 客户端运行。

唯一明确下一步：安装并选择兼容当前系统的完整 Xcode，重新执行 `bash tools/check-macos.sh`；通过后按现有计划先提取协议合同与可重复样本，再逐项实现共享引擎并与 Windows 真机对测，最后接入 Mac 原生界面。打印仍在首版范围之外。

## 协议梳理与共享解析器（2026-11-28，Mac）

- 分支 `main`，源基线为 `ac88d9f`；本节与协议文档、共享解析器、测试和 CI 步骤在同一个交接提交中交付（提交主题 `Add portable v1 framing and Mac development handoff`）。协议/工程搭建不升产品版本。
- 新增 `docs/wire-protocol.md`：逐项核对 MsgMng、SendMsg、ShareInfo、MakeDirHeader、DeviceIdentity 与现有 Python 对端测试；记录 v1 字段、身份/回执、加密合同和附件流。发现现代端协商后会选择 IPDict，因此明确将 IPDict 及固定加密向量列为未完成项，未将 v1 视为完整协议。
- 新增 `shared/engine/WirePacket.h/.cpp`：初始 v1 帧解析 C ABI，固定宽度整数、显式字节长度、借用输入的字节区间，无 Windows 类型/动态分配；保留包序号原文、中文/表情字节和多 NUL 扩展。严格子集与 Windows 原宽松解析的差异已在头文件和协议文档说明。尚未接入 Windows 或生产 Mac 客户端。
- 新增 `tests/protocol/v1-packets.txt` 和 `WirePacketTests.cpp`，七个样本是按源码规则构造的合成数据，不是抓包；覆盖发现、消息、回执、图片 offer 与 TCP 请求，以及逐字节截断、非法数字/溢出/空字段/空参数/清零输出。
- `bash tools/check-portable.sh`：退出码 0。日志 `build/portable-protocol.log`。
- `LANTRANS_SANITIZER_FLAGS='-fsanitize=address,undefined -fno-omit-frame-pointer' bash tools/check-portable.sh`：退出码 0，无 sanitizer 报错。
- `printf '#include "shared/engine/WirePacket.h"\n' | xcrun clang -x c -std=c11 -Wall -Wextra -Werror -fsyntax-only -I . -`：退出码 0，验证头文件可由 C 编译器使用。
- `git diff --check`：通过。macOS CI 已新增独立共享帧测试步骤，但本轮未触发/验证云端 CI。未执行 Windows 构建，原 Windows 产品源码未改。
- 再次检查 `xcode-select -p` / `xcodebuild -version`：仍为 CLT，后者失败；完整 Mac 基线尚未通过。完整 Xcode 的缺失不阻止上述独立协议工作。

## 另一端 agent 接续

在 Windows 工作副本先检查 `git status`，处理自身未提交修改，然后执行 `git pull --ff-only origin main`。读取 `AGENTS.md`、`docs/development.md`、本文件和 `docs/wire-protocol.md`。以实际拉取的提交为准；本轮 Mac 只验证共享解析器，没有重新执行 Windows 回归。请在 Windows 运行 `tools/check-windows.ps1` 并将命令、提交号与结果补回本文件。

## 下一步

Windows 接续验证（2026-11-29）：已读取并整合 Mac 提交 `3e1037d`。用 MSVC C++17 编译共享解析器和 `WirePacketTests.cpp`，全部 7 个合成样本及边界检查通过；新增最小 C++ 探针也编译运行通过。完整执行 `tools/check-windows.ps1 -Python .\build\test-python\Scripts\python.exe`，构建和现有核心回归全部通过，日志为 `build/platform-after-mac.log`。整合提交 `d27dcfb` 的 [Mac CI](https://github.com/Tinkerzyx/Lan_Trans/actions/runs/46172137977) 已通过 C++ 探针、Swift 互调与共享协议测试；该次 Windows 云端任务记录时仍在运行。新版入口在独立 CLT 下的正式执行结果由 Mac Agent 按下述任务补回。

1. Windows 端已读到 Mac 提交 `3e1037d`，包括实机 CLT/Swift 成功记录和 `docs/wire-protocol.md`。此前完整 Xcode 的安装待办由本节替代：当前不需要安装完整 Xcode。
2. Mac Agent 按 `docs/macos-agent-task.md` 使用已有 CLT 运行最小 C++ 检查、可选 Swift 检查及共享帧测试。只按实际缺项安装依赖；新入口已通过 Mac 云端验证，独立 CLT 实机的新版入口仍需补充执行记录。
3. 下一项协议任务是补齐 IPDict 与加密附件/目录流的固定向量和行为测试，再逐项迁移无界面共享引擎。v1 合成样本通过不等于现代 Windows 默认通信路径已覆盖。真实双端互通、Mac GUI 和签名尚未实现；打印后续补齐。

## Mac 独立 CLT 新版入口验收（2026-11-28，America/Los_Angeles）

按 `docs/macos-agent-task.md` 执行。拉取前工作区干净，`git -c http.proxy=http://127.0.0.1:7890 pull --ff-only origin main` 成功快进至 `main` / `6fb9440b997dd07617c7aec6ec25374e917546e7`。已重新读取最新 AGENTS、开发说明和双方交接；保留此前 Windows 与 Mac 的全部记录。

本轮实机为 macOS 27.0（26A8425）、原生 arm64；Git 2.54.0（Apple Git-157）、Apple Clang 21.0.0（clang-2100.4.1.1）、Swift 6.4.2。开发目录仍是 `/Library/Developer/CommandLineTools`；SDK 路径 `/Library/Developer/CommandLineTools/SDKs/MacOSX.sdk`，`xcrun --sdk macosx --show-sdk-version` 返回 27.2。未安装依赖，未更改全局开发目录或 Git 代理配置；无需为当前命令行阶段安装完整 Xcode。

原始日志位于本机被忽略的 `build/macos-handoff-6fb9440/`，以下命令均在仓库根目录执行，使用 `bash -c 'set -o pipefail; <命令> 2>&1 | tee <日志>'` 保留真实失败状态。

| 检查 | 实际命令 | 退出码 | 日志与结果 |
| --- | --- | --- | --- |
| 环境 | `sw_vers`、`uname -m`、`git rev-parse HEAD`、`xcode-select --print-path`、`xcrun --sdk macosx --show-sdk-path`、`xcrun clang++ --version`、`xcrun swiftc --version` | 0 | `environment.log`；工具及 SDK 可用 |
| 最小 C++ | `bash tools/check-macos.sh` | 0 | `cpp.log`；编译/链接/执行及 UTF-8 C ABI 成功 |
| Swift 桥接 | `bash tools/check-macos.sh --swift` | 0 | `swift.log`；C++ 检查及 Swift 中文/表情字节、库内存释放检查成功 |
| 共享帧 | `bash tools/check-portable.sh` | 0 | `portable.log`；7 个合成 v1 样本及非法输入/截断/uint32 边界成功 |
| 内存检查 | `LANTRANS_SANITIZER_FLAGS='-fsanitize=address,undefined -fno-omit-frame-pointer' bash tools/check-portable.sh` | 0 | `portable-sanitizers.log`；同组测试通过，无 sanitizer 报错 |

结论：`6fb9440` 的新版最小 Mac C++ 与可选 Swift 检查已在独立 CLT 实机通过，先前旧入口对 `xcodebuild` 的失败保留为历史记录，不再作为当前阶段阻塞。产品版本保持 `0.3.4`。本轮只新增交接结论和澄清开发说明，交付提交主题为 `Record successful standalone CLT checks on Mac`。

未运行：本机 Windows 回归、Mac GUI、真实 Windows/Mac 网络发现与文件互传、IPDict/加密附件兼容性、打印、签名公证。工具链与合成样本通过不代表这些能力完成。下一项协议任务仍为提取 IPDict 序列化/签名/加密封装及附件目录流参考向量；Windows 端提供真实引擎字节与兼容性验证，Mac 端据此补齐共享实现及 CLT/sanitizer 检查。不得通过关闭 Windows 能力协商绕过 IPDict。

## 任务 2：IPDict 无加密基础编解码实机验收（2026-11-28）

接单输入：`main` / `829897636fe552c72b0edb2da57919399140851c`，干净工作区快进拉取，已读取最新 AGENTS、开发说明、交接、派发任务、协议草案与 Windows 样本说明/生成器，并核对上游 TLib 源码。实现提交为 `7494a95`（`Add portable unencrypted IPDict codec and reference tests`）。保留双方既有记录和全部 8 个参考样本，产品仍为 `0.3.4`。

系统为 macOS 27.0（26A8425）原生 arm64；Git 2.54.0、Apple Clang 21.0.0，开发目录 `/Library/Developer/CommandLineTools`，SDK `/Library/Developer/CommandLineTools/SDKs/MacOSX.sdk`（27.2）。无依赖缺项，未安装依赖，未切换开发目录；未引入完整 Xcode、CMake 或加密库。

实现：`shared/engine/IPDict.h/.cpp` 的固定宽度 C ABI 管理库所有的不透明字典/列表句柄；解析复制输入，Entry 返回借用字节，嵌套读取返回独立所有的子容器；必须用同库 Free 释放。编码查询/写入均使用明确长度，不写末尾 NUL。逐项语义检查和构造回放对照见 `tests/protocol/IPDictTests.cpp`，C11 调用回环见 `IPDictC11.c`，公共检查入口已扩展。CI 使用该入口，但本轮尚未验收云端结果。

### 正常构建检查

`bash tools/check-portable.sh`，退出码 **0**。旧 v1 七个样本、新 IPDict 八个上游样本均通过。IPDict 每个样本验证字段/值、同构造顺序的编码和原样本逐字节一致；覆盖中文表情、空值、非 UTF-8/NUL/冒号二进制、插入顺序/覆盖、两种嵌套字典和整数列表。还覆盖逐字节截断、确定性字节变异、溢出/非法分隔符/重复键、尾字节/连续帧、1 MiB/条目数/深度边界，以及失败输出清零和失败构建不改变原内容。

### ASan/UBSan 检查

`LANTRANS_SANITIZER_FLAGS='-fsanitize=address,undefined -fno-omit-frame-pointer' bash tools/check-portable.sh`，退出码 **0**，全部测试通过且无 sanitizer 报错。原始输出分别为 `build/macos-task2-8298976/normal.log` 与 `sanitizers.log`；环境为 `environment.log`，退出码记录在 `results.txt`。测试管道以 `set -o pipefail` 和 `PIPESTATUS[0]` 保留实际状态。

### C11 接口检查

上述两个入口均执行 `cc -std=c11 -pedantic-errors -Wall -Wextra -Werror -c tests/protocol/IPDictC11.c`（输出对象到 build）并由 C++ 链接器链接 `IPDict.cpp` 后运行。退出码 **0**：两个公共头均可由 C11 使用，验证 C 到 C++ 的长度查询、无额外 NUL、句柄释放、独立解析所有权及 INT64_MIN 回环。对应原始编译/运行命令保留在 `tools/check-portable.sh`，PASS 输出在上述两份日志中。

### 限制、差异与派发端反馈

每容器限制 1 MiB、1024 个直接条目、key 256 字节；完整帧只消费第一帧并返回长度，裸容器和显式嵌套读取要求完整消费。显式嵌套读取携带深度，构建通过容器接口记录子树高度，根为 0，最多 16。无类型 raw bytes 不猜测嵌套，也不声明可在解析阶段扫描它的语义深度。失败无部分容器输出，构建保持原对象不变。

有意与上游不同：线上重复键拒绝（builder 仍按首次位置 upsert）；空/NUL/冒号/超长 key 拒绝；长度只接受 1..8 位完整 hex，整数严格检查 int64 溢出，拒绝宽松数字垃圾和尾条目分隔符；安全支持 INT64_MIN。允许 hex 大小写/前导零及负零，编码输出规范的小写/最短长度。细节、源码依据和借用/释放约定已同步 `docs/wire-protocol.md` 与头文件。

本轮任务已完成，无未解决失败；`git diff --check`、入口 shell 语法检查和参考样本未修改检查通过。未执行 Windows/MSVC、真实网络互通、生产 IPDict 消息/签名/加密语义、附件目录流、GUI 或打印；这些不属于本轮验收范围。Windows 派发端负责接收此次实现并做 MSVC 与上游对照验收，后续派发由对方安排。本轮不向用户转交开发操作。

## 任务 3 Mac 实现与验收（2026-11-28，America/Los_Angeles）

接单输入为 `main` / `10eacfb`。实现提交 `c2d80d6`，边界补充 `faf5ba0`，发现能力语义补充 `86e7e04`（本轮最终运行代码）。已按当前独立任务执行，不受归档任务 1/2 的范围限制。未升版本，`VERSION.txt` 及既有固定样本保持不变，未修改 Windows app/core/win7 或能力协商。

环境仍为 macOS 27.0（26A8425）原生 arm64、Apple Clang 21.0.0、独立 CLT 和 macOS SDK 27.2，未安装依赖或切换开发目录。原始日志/环境/退出码放在忽略目录 `build/macos-task3-10eacfb/`；最新日志对应最终运行代码，environment.log 保留执行前后提交信息。

### 共享假时钟与正常构建

`bash tools/check-portable.sh` 退出 **0**（`portable.log`）。保留全部 v1/IPDict 对照；新增发现状态和语义测试，覆盖身份验证/本机排除、同名同 IP 不同 ID、稳定 ID 更新路由/名称、未知/旧端点退出、45000 ms 租期边界、主动探测/读取不续租、1500/10000 ms 调度、ANSENTRY 十秒挑战、ENTRY/NOTIFY 有界回复、手动刷新、队列/目标去重及限额、零容量 drain、倒退和 uint64 溢出时钟。45 秒边界使用假时钟，没有以短时 UDP 测试冒充租期验证。

`DiscoveryWire.*` 复用已验收编解码，覆盖 v1 UTF-8/元数据与无加密 IPDict 的语义映射。将发现报文的加密/文件能力位作为对端信息保留，不将其误当正文已加密，也不回显为本地能力；真实签名/加密封装和业务命令明确返回 UNSUPPORTED。坏包/截断/非法身份不产生事件。自报地址不覆盖真实来源端点。

### 真实 UDP 回环

`bash tools/check-discovery.sh` 退出 **0**（`udp.log`）。独立 TEST 目标使用 SDK BSD sockets，fork 两个进程、两个系统分配的回环端口、不同固定测试身份与同名资料；分别以 v1/IPDict 数据报双向驱动共享状态。最终一次正常运行的实际 PID 为 73606/73607，端点 `127.0.0.1:59961` / `127.0.0.1:60910`。两端各发送/接收 12 包，均记录在线、资料更新、退出离线，非法包 3、未支持包 1、抽象广播跳过 1。重复包不重复建联系人，坏身份、截断、4097 字节包及业务消息不改变状态。

子进程最多 950 ms，父进程 4 秒截止并仅清理自己创建的子进程；另有 150 ms 无目标空闲和显式静默目标到期检查，无有效回应的定向诊断返回 3。自动验证不扫描/广播局域网，不改防火墙；本轮没有执行手工跨机器诊断。固定身份代码只在 `tests/discovery/` 独立目标中，无生产身份覆盖选项。探针启动/输出始终标识 TEST。

### Sanitizer 检查

`LANTRANS_SANITIZER_FLAGS='-fsanitize=address,undefined -fno-omit-frame-pointer' bash tools/check-portable.sh` 与相同前缀的 `bash tools/check-discovery.sh` 均退出 **0**，无 sanitizer 报错。对应 `portable-sanitizers.log` / `udp-sanitizers.log` 及 `.exit` 记录。真实 UDP、无对端和坏包场景同样执行 sanitizer 检查。

### C11 与所有权检查

共享入口编译并运行 `tests/discovery/DiscoveryC11.c`，以 `cc -std=c11 -pedantic-errors -Wall -Wextra -Werror` 真正编译 C，再链接 C++ 实现，正常与 sanitizer 运行均退出 **0**。覆盖句柄创建/同库释放、复制事件/快照/动作、显式时间、IPDict 发现编码/解析和 45000 ms 离线；公共边界不暴露 Windows 类型或 C++ 对象。状态对象仅创建时分配固定存储，读取输出均为副本；失败输出清零，wire 层异常不跨 ABI。

### 资源、差异与未覆盖范围

资源为 512 联系人、256 个手动/已知定向并集、512 排队动作、每名称/主机名 256 字节、每数据报 4096 字节；单轮发现最多 257 动作。满队列保留联系人更新并计数 dropped_actions，新的超限联系人返回 LIMIT；快照不会偷偷淘汰联系人。回复以确定性 1000 ms 节流和包序号抑制替代上游随机短延迟队列，ANSENTRY 挑战保持每设备十秒。时钟倒退保持状态，下一时间溢出时停用自动定时，不补发错过周期。完整接口、源码依据、严格语义差异、参数/退出码及手动定向用法见 `docs/discovery.md`。

本轮不声明 Windows/Mac 跨实体电脑互通，不实现生产 Mac 身份、签名/加密封装、聊天/附件、GUI、打印或发布。Windows/MSVC 未在本机执行；共享 Windows 构建入口已加入本轮状态/语义/C11 测试，Mac socket 代码不进入该入口。

### 云端检查

最终运行代码 `86e7e04` 的 [双平台 CI](https://github.com/Tinkerzyx/Lan_Trans/actions/runs/46179934242) **completed / success，两个任务全部成功**。Windows 包含完整产品构建/现有回归、上游 IPDict 参考字节核对和 `tools/check-portable.ps1` 的共享状态/语义/C11 严格编译运行；Mac 包含工具链/Swift、共享协议/状态/C11 和新增真实 UDP 回环。原始状态与步骤结果保存为 `build/macos-task3-10eacfb/ci-result.json`。此前运行被后续代码提交取代，不作为最终全通过证据。

交付结论：本项要求已完成，无未解决失败或依赖缺项。运行代码已推送，当前交接仅更新文档，不新增运行代码或省略失败测试。交回 Windows 派发端做接收与后续安排；用户无需代做开发操作。Windows 本机/跨实体机器验收仍由派发端另行记录，不能与本次云端 Windows 编译回归混为一谈。

## 任务 4 Mac 实现与交接（2026-11-28，America/Los_Angeles）

输入 `main` / `b7d9876`，实现提交 `6b65ed6`。本机仍为 macOS 27.0（26A8425）arm64、独立 CLT/Clang 21、已有 Python 3.9.6；未装新依赖，用户运行时不需要 Python。未修改 app/core/win7、共享模块或 VERSION.txt，也未修改 Windows 协商。

交付用户终端启动器与报告，默认 90 秒、上限 180 秒，目标默认端口 2425；自动测试只用自建回环/系统分配端口。手工模式显示 `LanTrans Mac TEST`，仅指定 IP/端口的有效非 EXIT 回应计入证据；无关来源不能使其成功。取消结果独立于收到回应的事实，probe 与 launcher 均取消退出 130，Windows 联系人状态始终标为 not_confirmed，不能以退出 0 代替双向验收。

### 正常、C11 与 UDP 检查

`bash tools/check-portable.sh`、`bash tools/check-lan-launcher.sh` 均退出 **0**。后者包括原 UDP 自测及新的 `LauncherTests.py` 标准库编排：匹配目标回应、无回应、有效无关来源、收到回应后取消、默认 90000/上限 180000 配置与超限、IPv4/端口/注入字符串、空输入/EOF取消、CXX=false 编译失败、报告退出码和分阶段状态，以及实际复制到含中文/空格路径后构建和执行。自测 950 ms/4 秒边界保留。手工 90/180 秒未作完整自然等待，以短时间自然到期与长配置取消检验，未声称执行了 90 秒真实双机观察。

### ASan/UBSan 检查

上述两入口以 `LANTRANS_SANITIZER_FLAGS='-fsanitize=address,undefined -fno-omit-frame-pointer'` 分别执行，均退出 **0**，没有 sanitizer 报错；最终正常/sanitizer 顺序执行，避免同目录编译产物冲突。日志分别为 `build/macos-task4-b7d9876/portable.log`、`launcher-final.log`、`portable-sanitizers.log`、`launcher-sanitizers.log`；环境为 environment.log。

额外保留七个真实启动器报告目录（build/lan-test-*），索引 `build/macos-task4-b7d9876/report-evidence.json`。报告含 report.txt、到达阶段的 preflight.log/probe.log；字段为 target/duration_ms/reason/exit/phase/preflight_exit/probe_exit/target_response/windows_contact/commit。路径结果为：target 0/response=1，silent 3/0，unrelated 3/0，cancel 130/1，input_error 2，input_cancel 130，compile_failure 1。原始数据留忽略目录，未上传设备信息到源码。

### Finder/Terminal 实际覆盖

通过原生 UI 在 Finder 定位并识别 `Start-Mac-Lan-Test.command` 为终端 Shell 脚本，尝试双击；工具返回禁止访问 com.apple.Terminal 的明确错误，无法继续观察或输入 Terminal。未绕过限制，不能宣告完整 Finder 双击流程通过。权限/LF/UTF-8、真实脚本/网络、中文提示、含空格路径、取消和报告均由独立自动化验证。这是本轮明确未覆盖项，不要求用户先代做开发步骤。

### 云端结果和交付范围

`6b65ed6` 的 [双平台 CI](https://github.com/Tinkerzyx/Lan_Trans/actions/runs/46185861987) **completed/success，两个任务全部成功**：新增 Mac 用户启动器报告和目标证据检查、原有工具链/共享/C11/UDP，以及 Windows 产品构建/既有回归/上游参考/共享 C11 均通过；原始步骤结果保存为 `build/macos-task4-b7d9876/ci-result.json`。Windows 本机未执行；真实 Windows/Mac 双机观察、系统权限拒绝现场、完整原生 Terminal 交互未验证。测试失败/取消均有明确非成功报告，不改防火墙或关闭其他进程。

派发端接收后确认入口及上述限制，再邀请用户双击 `tools/Start-Mac-Lan-Test.command`，填 Windows 网卡 IPv4，自动准备后运行约 90 秒，保存报告目录和 Windows 联系人截图/观察时间。用户不编译、不装完整 Xcode/加密库。操作卡 `docs/real-machine-test.md` 与详细说明 `docs/mac-lan-launcher.md` 已同步。后续真机验证由派发端组织，不将本轮回环自动测试冒充用户双机成功。

## 任务 5 Mac 实现与自动验收（2026-11-28，America/Los_Angeles）

接单 `main` / `58d85a0`，实现 `0a0491b`。已读取规定文档并按当前任务执行，无未提交修改被覆盖。系统为 macOS 27.0（26A8425）arm64、CLT/Clang 21、SDK 27.2；无依赖安装或开发目录切换。版本/Windows 产品和能力协商未变。

### 身份接口与材料

提供器使用 IOKit 的 IOPlatformExpertDevice/IOPlatformUUID，CF 显式 ASCII 长度转换，严格标准 UUID/compact +可选一对外括号/外围 ASCII 空白；非法字符、NUL、非 ASCII、错误长度/分隔、全 0/f 均拒绝。材料为 Mac 专用域（含 LF）的 25 字节前缀+32 字节规范化 UUID，57 字节，无尾换行/NUL，系统 CommonCrypto SHA-256，输出 68 字节 LT3 token。原始 UUID 仅在内存，不写入报告/网络/Git；生产 C ABI 无 UUID/token 覆盖参数或环境配置，无公共/随机 fallback，读/校验/哈希失败有不同状态并清零输出。

构建最低 API 12.0（SDK 对 kIOMainPortDefault 的标注），不是正式产品最低版本声明；显式链接 IOKit/CoreFoundation、系统 SHA-256 无额外库。otool 已核对依赖为系统 IOKit/CoreFoundation/libc++/libSystem。详细合同、所有权、失败输出、SDK header 依据与固定向量来源见 `docs/macos-identity.md`。

### 正常回归与离线进程

`bash tools/check-macos.sh --swift`、`bash tools/check-portable.sh`、`bash tools/check-lan-launcher.sh`、`bash tools/check-identity-launcher.sh` 均退出 **0**。原 fixed TEST、共享/C11/UDP/launcher 保持通过。新单元覆盖规范化拒绝、精确材料、两个由独立 Python hashlib 预计算的合成固定向量和 buffer/reader/hash 失败；C11 真正编译/链接调用公开 API。两个独立进程实际读取同一机器身份，输出仅 equal=true、format_valid=true；第二个进程改变 USER/HOSTNAME 环境但不改系统名，结果仍相等。原始 UUID/token 没有进入公开日志。

真实身份 DEV 入口仅在本机自建回环对端验证：多次独立启动 token 相等，名称与旧 TEST 区分，目标回应、静默、无关来源和回应后取消的退出/报告均正确。此结果不是 Windows 联系人两次启动观察。

### ASan/UBSan 与本机证据

对 portable、固定 launcher、identity launcher 以 `LANTRANS_SANITIZER_FLAGS='-fsanitize=address,undefined -fno-omit-frame-pointer'` 顺序执行，均退出 **0**，无 sanitizer 报错。本机忽略目录 `build/macos-task5-58d85a0/` 保存普通/对应 sanitizer 日志、环境/链接记录。新入口报告保留 `build/identity-lan-test-*`，索引为 `build/macos-identity/launcher-evidence.json`，没有把实际 token/UUID 推到源码或 CI 输出。

### 交付入口与范围

新增 `tools/Start-Mac-Identity-Lan-Test.command`（真实机器身份、LanTrans Mac REAL DEV），旧 `Start-Mac-Lan-Test.command` 保留固定 LanTrans Mac TEST。两者共用 mac-lan-test-common.sh，网络实现仍复用原发现探针源，真实目标编译时排除固定身份函数及 self-test；生产 API 只有读取本机身份。默认 90 秒/上限 180 秒、显式目标/不广播、取消 130、报告/Windows 用户观察分离不变。

本轮没有连接此前 Windows 目标，没有要求用户提前重跑两次；操作卡已说明审阅后退出旧 TEST 再用新 REAL DEV 入口顺序运行两次、保存报告和 Windows 观察。没有真实身份 Windows 两次配对/GUI/聊天/附件的完成声明，Terminal 工具限制未绕过。

### 云端与回传

`0a0491b` 的 [双平台 CI](https://github.com/Tinkerzyx/Lan_Trans/actions/runs/46191085009) **completed/success，两个任务及全部检查步骤通过**：Mac 包含新真实身份/DEV 入口，Windows 原产品/上游参考/共享 C11 保持通过。原始状态与步骤保存为 `build/macos-task5-58d85a0/ci-result.json`。Windows/MSVC 未在本机执行；Mac 新增检查不输出 UUID/真实 token，原两平台任务保留。无本轮自动检查失败或依赖缺项，交回派发端审阅接收；用户真实两次配对仍未执行。

## 每次交接要更新的内容

## 任务 2 Windows 验收（2026-11-29）

- 已快进同步到 `92d47182b50efce8f261bc0014fd493c070fbbae`，核对实际实现提交 `7494a95`、Mac 任务与协议合同；八组固定参考文件及 VERSION.txt 未被修改。
- 审查了 C ABI 的不透明句柄和借用/复制/释放约定、异常边界、长度计算、顺序保持、整数溢出、事务性更新及资源限制。未发现阻塞任务 2 的缺陷；严格子集与上游的差异已明确记录，未宣告签名或完整 IPDict 消息兼容性。
- 在 Windows 以 MSVC C++17 `/W4 /WX /MT` 编译运行，v1 七个样本和 IPDict 八组上游样本、语义/逐字节构造回放、变异/截断、资源边界及所有权检查均通过。C11 文件使用 `/TC /std:c11 /W4 /WX /MT` 真正作为 C 编译，再与 C++ 实现链接运行，INT64_MIN、长度与释放检查通过。
- 已整理为可重复命令 `powershell -NoProfile -ExecutionPolicy Bypass -File tools/check-portable.ps1`，本机退出码 0；Windows CI 新增同一入口，避免以后只在 Mac CI 编译共享实现。
- 运行 `tests/export-ipdict.ps1`，上游序列化/解包/重包回环通过，生成字节与固定参考文件哈希完全一致。该次改动未接入生产引擎，不重复声称执行新的产品网络验收。
- 已核对 `92d4718` 的 [双平台 CI](https://github.com/Tinkerzyx/Lan_Trans/actions/runs/46175290528) 完成且全部成功；新添 Windows 共享协议 CI 步骤的结果以其后提交为准。Mac 实机 sanitizer 的结果依据回传记录，本机没有冒充执行 macOS 检查。
- 验收结论：任务 2 通过。下一阶段由 Windows 端先准备上游签名/加密封装的参考数据与明确合同，再派发下一实现任务；不要求 Mac 端提前安装密码学依赖。

派发补充（2026-11-29）：`28183e1` 的 [双平台 CI](https://github.com/Tinkerzyx/Lan_Trans/actions/runs/46176317798) 已全部成功。为让 Mac 端独立推进，现将不依赖密码学参考向量的发现逻辑和 UDP 测试探针单列为任务 3；签名/加密材料继续归 Windows 后续准备，二者互不阻塞。此前“下一任务等待参考数据”的描述由本次独立任务派发替代。本轮仅更新任务文档，不改变运行代码或产品版本。

Windows 派发记录（2026-11-29）：本轮远程新增仅涉及三份交接/开发文档，未修改产品源码。验收 Mac 实机执行记录为工具链阶段通过，未宣告产品部署或跨机通信通过。新增 `tests/export-ipdict.ps1` / `protocol-reference.vcxproj` / `protocol/ExportIPDict.cpp`，直接调用当前上游 TLib，生成八个序列化参考样本并进行上游解包/重包逐字节回环。首次有意生成后再次以默认只读核对模式执行成功；样本说明见 `tests/protocol/ipdict-reference.md`。这些是上游序列化器的测试构造输入输出，不是抓包，不包含签名或加密。Mac 当前即可基于它们开始任务 2，不新增依赖。产品版本仍为 VERSION.txt 的值。

记录工作分支/提交、完成的具体行为、真实执行的检查及结果、失败或尚未验证的范围和唯一明确的下一步。日志/临时产物放在 `build/`，结论写入本文件。切换机器前提交并推送；另一端先处理自身未提交修改再拉取。

## 任务 6 Mac 离线密码学交付（2026-11-28，America/Los_Angeles）

接单基线 `main` / `a715ec5`，实现 `b3d99b5`，先读开发/协议/交接及 Windows 的参考合同。交付共享 Sign/Verify/Seal/Open C ABI 和 macOS Security/CommonCrypto backend，具体算法、系统接口、内存所有权、失败语义、128 位 CTR 进位修正及资源限制见 `docs/ipdict-crypto.md`。输入密钥/Windows 参考/负样本保持原值，版本仍为 0.3.4，未改 Windows 产品引擎和发现能力。

### 本机实际检查

以下命令均退出 **0**，日志位于忽略目录 `build/macos-task6-a715ec5/`：

- `bash tools/check-macos.sh --swift`。
- `bash tools/check-portable.sh`、`bash tools/check-lan-launcher.sh`、`bash tools/check-identity-launcher.sh`。
- `LANTRANS_CRYPTO_PYTHON="$PWD/build/crypto-python/bin/python" bash tools/check-macos-crypto.sh`：四组 Windows 真实方法参考逐字节签名/covered 一致且全部 Mac Open 成功；七组 CTR 一次/逐字节分片一致；十七组坏包全部失败且输出清零；真正 C11 调用通过；独立 Python 同时验证新生成 Mac 样本与固定 Windows/负样本。
- 上述 portable、固定 launcher、identity launcher、crypto 各加 `LANTRANS_SANITIZER_FLAGS='-fsanitize=address,undefined -fno-omit-frame-pointer'` 顺序执行，均退出 **0**、无 sanitizer 报错。

补充检查包括 NULL/短缓冲、DER 类型/尾字节/截断/错误指数、随机源失败、非末尾 SIGN、额外外层字段、CTR 原地处理/累计 60000 字节预算，以及 signed 帧本身可容纳但加外层后超限时拒绝。编译同一输出目录的检查严格串行，没有普通和 sanitizer 相互覆盖运行。

### 依赖、实际修复和材料

系统为 macOS 27.0 arm64、CLT/Clang 21、SDK 27.2。只用系统 Security/CoreFoundation/CommonCrypto；无完整 Xcode、Homebrew、OpenSSL 或用户运行依赖安装。初次检查发现缺少显式 CoreFoundation 链接及 CommonCrypto 的低 64 位 CTR 进位差异，均已修正并重跑全部相关检查。C11 编译最低版本也统一为 12.0，消除链接版本警告。

独立 oracle 开发环境创建于忽略的 `build/crypto-python`。实际命令 `python3 -m venv build/crypto-python` 后，系统 Python 3.9 无法满足 Windows/CI 的 `cffi==2.1.1`，原 requirements 不改；使用 `build/crypto-python/bin/python -m pip install cryptography==50.0.2` 安装兼容组合 cffi 2.0.0、pycparser 2.23、typing_extensions 4.16.0。该 Python 仅用于开发核对，CI 保持 Python 3.13/锁定 requirements。一次回归编排误将 venv 可执行路径解析成系统 Python，导致 oracle 缺模块；已修正为保留 venv 路径并重跑通过，无待解决运行失败。原始安装与检查日志均留 build，不上传实际设备身份或正文。

`tests/protocol/mac-crypto-reference.txt` 是本机实际 Seal/System RNG 生成、实际 Open 回验并通过独立 Python 的公开合成快照，四组所有字段及七组 CTR 齐全。其 envelope/session_key/iv 新生成，不复制 Windows 密文。生产 ABI 没有随机覆盖入口或默认测试密钥。

### 交接范围

CI 新增 Mac 密码学/C11/oracle，以及 Windows 共享编排严格编译、真实旧引擎读取 Mac 快照的 ExternalVectors 检查；云端结果见本项末尾。Windows 本机 ExternalVectors、真实跨机聊天、公钥交换/持久化、消息回执/重传和 GUI 尚未执行或实现。本项为离线算法兼容，不宣告网络聊天完成。用户本轮无需操作。

交回 Windows 派发端：同步本回传后执行 `tests/export-crypto.ps1 -ExternalVectors tests/protocol/mac-crypto-reference.txt` 及既有固定回归，记录其本机验收，再由派发端接续会话层任务；Mac 本项输入没有缺项。

### 任务 6 最终云端回执

实现 `b3d99b504e0844094b7923f0811be1bed18d9e13` 的 [双平台 CI 46225331151](https://github.com/Tinkerzyx/Lan_Trans/actions/runs/46225331151) **completed/success，两项任务及全部步骤通过**。Windows 在 5m13s 完成原产品构建/完整核心回归、上游 IPDict/密码学参考、真实 Windows 引擎对 Mac 合成快照的 ExternalVectors 反向检查，以及共享 Crypto C++17 `/W4 /WX` 和 C11 编译。Mac 在 1m34s 完成既有工具链/共享/UDP/身份/启动器及新增密码学/C11/独立 oracle。`gh run view ... --json status,conclusion,jobs,url,headSha` 原始结果保存为 `build/macos-task6-a715ec5/ci-result.json`，已核对精确 headSha 和所有步骤 success。无本项未解决自动检查失败。

Mac 任务 6 的代码、合成材料和回执已完成；待 Windows 派发端按上述入口进行其实体机接收和记录，再派发会话层任务。CI 的 Windows 结果不冒充派发端本机或跨机聊天验收。

## 任务 7 Mac CHAT DEV 实现与本机回传（2026-11-28，America/Los_Angeles）

接单基线 `main` / `1f5ee23`；实现 `b842a87`。读取规定开发/交接/密码学及新聊天合同、Windows 实际引擎独立对端脚本。任务 6 的 EC 修正和完整能力参考保持，不改 Windows 产品/上游引擎/旧两个发现入口，未发布产品，VERSION.txt 仍为 0.3.4。

### 交付行为与接口

新增 `shared/engine/Chat.*`：已固定对端的发送/先认证后投递、待发/正确关联 v1 十进制回执、原封装 1/3/7 秒重试和 10 秒失败、有限去重/冲突/事件快照。C ABI 采用固定宽度类型、显式 UTF-8 长度和借用 key/copy profile 的所有权；边界、限额、过载、迟到回执和重放限制见 `docs/mac-chat-dev.md`。实体发送包号/公钥交换字段依据现有 Windows 源码额外核对：允许真实 CAPUTF8 的 FLG=0x1c00100、Windows 附加资料字段与大小写公钥十六进制，不锁死 EC 为 Mac 固定值。

系统 backend 新增临时 RSA2048 生成及显式 PKCS#1 公/私钥导出；存储只使用当前 uid 下 `Library/Application Support/LanTransDev` 的一套隔离文件方案。私钥、0700 目录/0600 单链接文件、descriptor-relative no-follow、原子拒绝替换/fsync、丢失/损坏/权限错误与同 ID 换钥阻断均已实现。公钥 pin 先保存，公钥随后保存，部分失败保持拒绝状态；不静默恢复成首次信任。没有 Keychain、生产测试密钥/身份覆盖或新增用户运行库。

新增 `tools/Start-Mac-Chat-Test.command` 自动构建后使用真实机器身份/新生成并持久保留的私钥。指定 IPv4:2425、限频协商、明确首次 yes、单行 UTF-8、实时入站/待发/送达/失败、/quit/Ctrl+C/EOF、默认 10/最多 15 分钟。接收缓冲 60001 并检查截断，socket 自身缓冲显式扩展，16KiB 正文不会受发现的 4096 或系统默认发送缓冲限制。用户不需要编译命令或 Python；操作卡、系统 API、存储/错误合同见 `docs/mac-chat-dev.md`。

### 实际执行的自动检查

以下命令均退出 **0**，完整原始日志位于忽略目录 `build/macos-task7-1f5ee23/`：

- `bash tools/check-macos.sh --swift`。
- `bash tools/check-portable.sh`、`bash tools/check-lan-launcher.sh`、`bash tools/check-identity-launcher.sh`。
- `LANTRANS_CRYPTO_PYTHON="$PWD/build/crypto-python/bin/python" bash tools/check-macos-crypto.sh`，含派发端新增的完整 Windows EC 参考；固定参考/Mac 快照不修改。
- `LANTRANS_CRYPTO_PYTHON="$PWD/build/crypto-python/bin/python" bash tools/check-macos-chat.sh`：假时钟状态/容量/迟到回执/快照/重试，真正 C11，独立 Python 密码学 UDP 对端、两个实际 Mac 进程双向聊天及启动器失败/取消检查。
- 上述 portable、固定 launcher、identity、crypto、chat 各加 `LANTRANS_SANITIZER_FLAGS='-fsanitize=address,undefined -fno-omit-frame-pointer'` 顺序执行，均退出 **0**，无 sanitizer 报错。同目录普通和 sanitizer 不并行编译。

新协议/进程覆盖：双向中文/表情/LF/16KiB、完整 Windows 风格字段/能力、重复仅显示一次且重发回执、同 PKT 内容冲突、丢首回执后的相同封装重试、错误来源/身份/旧包号/模式/附件/UTF-8/签名、61000 超限和 65507 截断 UDP、首次拒绝/取消、公钥跨重启保留/无需重复同意、同 ID 换钥、私钥/固定公钥损坏/丢失/不安全权限/符号链接、CLI 不接受测试覆盖参数、启动器空/非法/注入/多播输入、构建失败及只清理自身编译进程组。生产密钥生成测试全部位于新建临时目录；未读取或写入真实用户 LanTransDev。

### 环境与依赖

沿用 macOS 27.0 arm64、CLT/Clang 21、SDK 27.2。构建目标最低 12.0，链接 Security/CoreFoundation/IOKit 与系统 CommonCrypto，不安装完整 Xcode/Homebrew/OpenSSL。不增加用户运行依赖；独立对端复用任务 6 的忽略 venv（cryptography 50.0.2 等），CI 仍使用既有 Python 3.13/requirements。

实现期间的可定位失败均已修复重跑：Bash 3 空数组与 set -u、SecKey RAII 类型转换、系统默认 UDP 大包发送缓冲、完整 Windows 可选标志/公钥大小写。无未解决本机自动检查失败。运行报告只记阶段/计数/错误，真实 UUID/私钥/会话密钥/正文不进 Git 或公开日志。

### 云端与交接边界

新增 Mac CI 状态/C11/独立对端/存储/启动器检查，Windows 新增 Chat C++17/C11 严格编译；原真实 Windows `tests/ipdict_chat_pair.py` 和全部产品/参考回归保留。运行提交与 CI 结果见本节末尾。

本轮没有连接此前用户的 Windows IP，没有自动读取 Windows UI、观察原生 Finder/Terminal 双击流程或宣告实体双机聊天。Terminal 工具限制继续遵守；不让此限制阻止 headless 代码交付。派发端收到代码/回执后先审查并做 Windows 接收，再按操作卡安排 Windows 发一条、Mac 发一条及两侧用户观察；Mac 本项协议输入无缺项，用户当前无需手动操作。

### 任务 7 最终云端回执

运行提交 `b842a876dd4709cabd51226a02d6cadf8621a099` 的 [双平台 CI 46231840247](https://github.com/Tinkerzyx/Lan_Trans/actions/runs/46231840247) **completed/success，两个任务及全部步骤通过**。Mac 1m17s 完成旧工具链/共享/UDP/发现/身份/密码学及新 Chat 状态、C11、存储、独立 Python UDP、双 Mac 进程和启动器检查。Windows 5m2s 完成原产品/核心回归、上游 IPDict/密码学/Mac 快照反向检查、真实 Windows 现代聊天协商/去重/重传/回执，以及 Chat C++17 `/W4 /WX` 和 C11 编译。`gh run view ... --json status,conclusion,jobs,url,headSha` 原始状态保存为 `build/macos-task7-1f5ee23/ci-result.json`，已核对精确 headSha 和全部步骤 success。正常链接清单为 link-normal.log，环境为 environment.log。

代码、操作卡和回执已回传；本项无未解决自动检查失败或协议输入缺项。Windows 派发端本机接收与用户辅助实体双机聊天尚未执行，留由派发端按上述操作卡组织并记录；不把云端 Windows 或两个 Mac 回环算作实体机验收。

## 任务 9 Mac 诊断与受控恢复交付（2026-11-29，America/Los_Angeles）

接单并快进同步到 `main` / `4b16688`，实现 `5d0ebe1`，已读取规定开发/交接/任务 8 接收/CHAT DEV 文档。保留派发端 READY 前 /quit=quit_before_ready/3，READY 后 0、取消 130；不修改旧实机报告或为 rejected=12/22 补造逐包原因。未连接用户的 Windows IP或真实用户 LanTransDev，不需要用户重新手动聊天。

### 实现与报告合同

共享 ABI 兼容新增 `LT_ChatReceiveEx` 当次粗粒度 outcome，旧 Receive 符号、返回值和统计/事件行为保留。Open 失败统一 AUTH_FAILURE，语义/身份/正文分类只发生在验签成功后；不会通过未验签正文做诊断。真正 C11 与假时钟检查覆盖旧/新调用、来源/认证/重复/未知或迟到回执。

Mac 增加 startup/storage/socket/discovery/key_exchange/await_trust/ready/exiting、最后成功阶段/退出前阶段/耗时/ever_ready；schema_version=2 保留原字段，以互斥 packet.* 明确 accepted/ignored/rejected，总和可核对。阶段/输入/系统事件分开，最多 32 条相对时间诊断，满后只累计 dropped，不存原报文、指纹/公钥、token/IP或正文。报告启动/最终保存都检查，无法保存返回非零并固定提示；report_complete 区分启动快照/完整结束，析构不抛异常。存储/绑定有固定错误码，未削弱权限/no-follow/原子禁止替换/缺失不重生策略。

/status、/help 不改变信任/包号或消费消息；确认期间也可用。空行不发送（共享 ABI 仍允许空 BODY），超长行丢弃至换行后可继续，有效 UTF-8/NUL 规则保留，显示替换 ESC/ASCII 与 C1 控制字符。launcher 参数/构建/取消报告加 schema、原因和秒级阶段耗时，并检查自己的报告保存。全部合同/原因表/恢复边界见 `docs/chat-diagnostics.md`，操作卡见 `docs/mac-chat-dev.md`。

### 实际命令与结果

以下均退出 **0**，原始日志位于忽略目录 `build/macos-task9-4b16688/`：

- `bash tools/check-macos.sh --swift`。
- `bash tools/check-portable.sh`、`bash tools/check-lan-launcher.sh`、`bash tools/check-identity-launcher.sh`。
- `LANTRANS_CRYPTO_PYTHON="$PWD/build/crypto-python/bin/python" bash tools/check-macos-crypto.sh`。
- `LANTRANS_CRYPTO_PYTHON="$PWD/build/crypto-python/bin/python" bash tools/check-macos-chat.sh`：原聊天/存储/启动器回归、新 fake-clock/C11/诊断进程/受控恢复全部通过。
- 对上述 portable、固定 launcher、identity、crypto、chat 分别加 `LANTRANS_SANITIZER_FLAGS='-fsanitize=address,undefined -fno-omit-frame-pointer'` 顺序执行，全部退出 **0**、无 sanitizer 报错。同一输出目录普通和 sanitizer 不并行运行。
- `build/crypto-python/bin/python tests/chat/LauncherTests.py "$PWD"` 补核启动器新 schema/原因/阶段/耗时字段与原取消清理，退出 **0**，日志 launcher-schema.log。

新进程证据包括：启动参数失败时最后成功阶段为 none；静默目标分别停在发现/交换阶段，存储私钥丢失和绑定占用的具体错误；背景/坏包互斥分类、统一认证失败、未知/迟到回执、计数和阶段时间合计、32 事件上限/丢弃、确认时 /status 不拒绝、不消费包号，空行/两次超长行/无效 UTF-8/NUL 后继续正常发送；报告创建和最终保存失败均非零且不假报成功；接收限流后计数仍互斥，随后有效聊天恢复。

同一隔离存储正常退出后重启，实际系统公钥与私钥摘要不变、同对端无需重确认，重新完成双向文本/正确回执。自建对端停止时等待 10 秒超时，随后同 ID/同钥/同端点恢复，新消息双向成功；旧失败条目不复活，迟到旧回执不能完成新包。同 ID 换钥仍立即阻断，原损坏/权限/符号链接/缺失数据检查保持通过。全部生成密钥和新存储只在临时目录，不在生产入口提供测试覆盖参数。

### 环境、修复与范围

沿用 macOS 27.0 arm64、CLT/Clang 21、SDK 27.2、系统 Security/CommonCrypto/IOKit/CoreFoundation，用户运行依赖无新增，不装完整 Xcode/Homebrew/OpenSSL；独立对端复用任务 6 的忽略 Python venv。VERSION.txt、Windows 产品/上游代码及固定协议参考不改。

开发检查曾发现测试过早注入（socket 未绑定）和误把大于接收 buffer 的包期待为未截断 oversize，已修正为等待真实启动完成及分别测试 60001 超限/65507 截断；阶段时间断言也改为包含实际 RSA 准备耗时，不假设整段时长都用于发现。所有相关检查已重跑通过，无待解决本机失败。仅新增诊断，不据这些新结果推断旧用户报告原因。

恢复范围为同存储重启和同 ID/公钥/端点下的有限会话恢复；端点变化需退出重选，累计系统 I/O 失败达 20 次会结束并需重新启动。没有背景守护/扫描、自动删除存储/接受新钥、明文降级或承诺睡眠/换网/任意长期断线无缝恢复。Terminal 工具限制继续遵守，未自动访问原生 Terminal 或 Windows UI。

### 云端回传

Mac 现有 CI 入口已包含新诊断与恢复测试，Windows 旧产品、真实现代聊天/指纹/参考及 Chat MSVC/C11 编译保留。源码提交及本轮双平台结果见本节末尾。代码/报告语义交派发端接收；单文件协议合同和后续派发由 Windows 端推进，本轮不提前开发附件。

### 任务 9 最终云端回执

运行提交 `5d0ebe1947fff335f62c80116b9d7493d7a837d6` 的 [双平台 CI 46262718051](https://github.com/Tinkerzyx/Lan_Trans/actions/runs/46262718051) **completed/success，两项任务及全部步骤 success**。Mac 实际通过新阶段/计数/有界事件/输入/持久信任重启/对端恢复/报告失败检查，以及原工具链、Swift/C++、共享/C11、发现、身份、密码学；Windows 实际通过原产品全套回归、上游固定/Mac/完整能力密码学参考、真实现代聊天/回执、公开指纹及共享 Chat MSVC/C11 编译。

通过 `gh run view ... --json status,conclusion,jobs,url,headSha` 独立核对精确 headSha、两项任务和每个步骤，保存 `build/macos-task9-4b16688/ci-result.json`。watch 期间有一次 API unexpected EOF，重连后读到最终 success，未把查询失败当成运行失败或据缓存提前判定。环境及普通链接清单为同目录 environment.log、link-normal.log，无新增用户运行依赖、无未解决自动检查失败。

最后补齐启动未完成时 last_success_stage=none，并对新状态重跑完整 chat 普通与 ASan/UBSan；接收限流与其后恢复也分别通过两种构建。回传范围仅代码/诊断语义及受控回环恢复；派发端 Windows 本机接收和新一轮实体机恢复未在本机执行，不新增此类完成声明。此最终记录仅文档，skip ci；用户本轮无需操作。

## 任务 10 原生 Mac 聊天应用回传（2026-11-29，America/Los_Angeles）

接单基线 `main` / `9609273`，已读取规定开发/交接/聊天/诊断和 product-roadmap。优先交付真实 SwiftUI `.app`，没有等待附件输入或继续只做终端调整。Windows/上游产品源码、VERSION.txt 和官方七帧 ICO 保持不变，当前为本地聊天开发交付，不发布/升版。

### 可运行交付与分层

普通 app 为 `build/macos-app/LanTrans.app`，保留权限的 zip 为 `build/macos-app/LanTrans-macOS.zip`（约 2.1 MiB）。构建 `bash tools/build-macos-app.sh`；使用不需 Terminal/Python/Node/工具链，运行时不回找 repo 或 VERSION。标题从 bundle 元数据读取，实际为 LanTrans Ver. 0.3.4；图标由官方 ICO 系统派生，加入上游完整 BSD 通知。本地 ad-hoc 签名，不是 Developer ID/公证/正式分发验收。

SwiftUI/主线程模型置于 macos/，窄 C ABI/终端无关会话位于 platform/macos/MacSession*。从 ChatDev.cpp 提取同一份存储/UDP/协商/信任/Chat/诊断到 MacSessionEngine，CLI 薄适配只保留命令和 stdin/stdout；GUI 不启动 CLI 子进程、不解析 stdout、不另抄网络/加密逻辑。真实身份/严格 LanTransDev 私钥和 pin 共用，GUI 名 LanTrans Mac，CLI 原 CHAT DEV 名保留。Caches 日志与密钥根分离，没有先建密钥根来放报告。

一个后台 worker 拥有 socket/key/Store/Chat，Swift 私有串行队列只做 C 调用/复制，回主线程更新 UI。generation/sequence 阻止旧会话事件、迟到确认和错误消费；命令/事件及窗口消息均有界。准备中取消、重复连接、过期确认和关闭/释放均有专测。GUI 无 CLI 十分钟上限，关窗/Cmd+Q 异步断开，最长等五秒；系统密钥操作不能硬中断，结果不会用于已取消的新会话。详细 ABI、所有权、适用边界、操作卡和输出路径见 `docs/macos-app.md`。

### 实际原生窗口观察

使用当前允许的原生 UI 工具实际打开普通 app，观察官方图标/严格标题、空状态和非法 IP 错误。独立 test app 连接自建合成回环对端，实际点击拒绝→未建立聊天、重新连接→明确测试确认，看到真实收到的中文/表情/LF，粘贴多行并点击发送，实际观察待发→送达；对端独立解密核验，两条出站/一条入站的证据为 `build/macos-task10-9609273/ui-peer/result.json`。断开和同 pin 重连无需再确认；执行原生 zoom/minimize/Raise，随后送达仍可见。关闭最后窗口及 Cmd+Q 后实际进程不再存在。没有使用 Terminal UI、绕过拒绝或替用户接受真实系统本地网络权限。

浅色外观在隔离 test app 进程内设置，不改用户全局主题；观察其放大后可读。普通 app 复制到 `build/App Copy 中文/LanTrans.app` 后用原生路径实际打开，标题/窗口正常，退出正常。没有直接观察 Finder 双击手势、真实中文输入法组合选字、系统网络授权现场或真实 Windows GUI 双机往返，不把粘贴/headless/model/合成窗口观察冒充这些检查。

截图及观察索引在 `build/macos-task10-9609273/`：window-empty.png、window-error.png、window-trust-synthetic.png、window-chat-synthetic.png、window-resized.png、window-light.png、window-copied-app.png、ui-observation.json。只将不含真实用户内容的合成聊天截图复制到 `docs/images/task10-native-chat-synthetic.png`，供派发端直接看；信任框里的测试指纹和真实原始材料均不作用户证据上传。

### 实际命令与结果

以下均退出 **0**，原始日志留 `build/macos-task10-9609273/`：

- `bash tools/check-macos.sh --swift`；`bash tools/check-portable.sh`、`bash tools/check-lan-launcher.sh`、`bash tools/check-identity-launcher.sh`。
- `LANTRANS_CRYPTO_PYTHON="$PWD/build/crypto-python/bin/python" bash tools/check-macos-crypto.sh` 和 `... bash tools/check-macos-chat.sh`，保持原固定/C11/真实身份/终端聊天、诊断和恢复回归。
- `LANTRANS_CRYPTO_PYTHON="$PWD/build/crypto-python/bin/python" bash tools/check-macos-app.sh`：普通/test bundle、Swift 模型、实际 Swift Transport/Model→C ABI 与独立密码学对端、真正 C11、包/签名/权限/复制验证和 C++ 生命周期全部通过。实际桥接双向中文/表情/LF、丢首回执后相同封装重试、去重、断开再连接、同公钥无需重确认；不是只测旧 CLI。
- `bash tools/check-session-lifecycle.sh`：重复连接、准备中取消、过期 trust/consume、Free 不阻塞 UI及一秒内端口释放；C11 单独作为 C 编译/链接并调用。
- portable、旧固定 launcher、identity、crypto、提取后的 chat、session lifecycle 以 `LANTRANS_SANITIZER_FLAGS='-fsanitize=address,undefined -fno-omit-frame-pointer'` 顺序执行全部通过，无 sanitizer 报错。
- `LANTRANS_CRYPTO_PYTHON="$PWD/build/crypto-python/bin/python" bash tools/check-swift-model-sanitizers.sh`，Swift 模型和实际异步桥接另行 ASan 通过。普通 app 与这些 sanitizer 目录分离，zip 仅取正常构建。
- 最后补核超时恢复草稿、退出期间迟到 callback 不复活模型，并重跑 app/Swift ASan；最终 app 重建及 PackageTests 再次通过。link-normal.log 确认只有系统库/框架和 /usr/lib/swift，无 CLT/build/sanitizer runtime 加载依赖；PackageTests 核对 zip 可执行权限、版本、官方七帧 ICO、不带测试构造符号/密钥/日志/缓存和中文空格路径复制。

### 环境与开发修正

环境为 macOS 27.0 arm64、CLT Clang 21/Swift 6.4.2、SDK 27.2，目标仍为 macOS 12.0。无完整 Xcode/Homebrew/Electron/第三方 UI/新增用户运行库，独立对端复用已有忽略 venv；环境记录 environment.log。独立 CLT 没有新 SDK 的 SwiftUI State 宏插件，改用 ObservableObject/@Published 状态后正常构建，未绕过 API availability。提取过程补齐异步拒绝后紧接 /quit 的顺序、退出后的迟到确认/回调、C 异常边界与事件复制；旧回归全部通过。

PackageTests 初次把 otool 输出首行的被检验文件路径误当成依赖，修正为逐条检查实际加载项，未放宽 CLT/build/sanitizer 依赖禁止。无待解决本机自动失败。测试 mock/身份/存储覆盖只存在独立 test 目标；普通 app 扫描无 LT_MSTestCreate/测试参数，实际用户存储和此前 Windows IP未被此轮自动测试触及。

### 云端与接收范围

Mac CI 新增原生 app/Swift 桥接模型/生命周期/打包检查及普通 zip artifact；Windows 原产品/共享/C11、真实现代聊天/指纹、文件元数据参考保持。源码与本轮 CI 结果在末尾回填。派发端收到先接收界面/桥接/包和未测边界，再组织用户直接窗口试聊；文件/图片后续接同一个 app，本轮不冒称文件体或实体 GUI 聊天已完成。

### 任务 10 最终云端回执

源码提交 `7aa7e7693e53a3d86072f246c2ae7a6a27a1f263` 的 [双平台 CI 46274536470](https://github.com/Tinkerzyx/Lan_Trans/actions/runs/46274536470) **completed/success**；独立读取 JSON 核对精确 headSha、两项 job 和全部步骤均 success，原始结果保存在 `build/macos-task10-9609273/ci-result.json`。Windows 原客户端及真实加密/现代聊天/指纹/MSVC/C11 回归全通过；Mac 旧回归以及本次新增 Swift 实际桥接、模型、生命周期、正常 app/包检查全通过。无待解决自动检查失败。

[Mac 应用 artifact](https://github.com/Tinkerzyx/Lan_Trans/actions/runs/46274536470/artifacts/15315199709) 名为 `LanTrans-macOS-7aa7e7693e53a3d86072f246c2ae7a6a27a1f263`，已核对上传且未过期（CI 保留七天）；下载解开内层 `LanTrans-macOS.zip` 可得 `.app`。本机普通产物继续为 `build/macos-app/LanTrans.app` / `LanTrans-macOS.zip`。本次接收物是原生聊天开发版，未做 Release/公证/升版。

实体 Windows 与 Mac GUI 聊天、真实输入法组合和权限现场尚未验收，已明确留给派发端接收与组织；本轮不需要用户再跑终端。最后这次仅补齐回执，使用 skip ci，不重复触发已通过源码的构建。

## Windows 接收任务 10 / 派发任务 11

拉取至 `e362477`；任务 10 原实现 `7aa7e76` 的双平台 CI 46274536470 已由 Windows 独立查验 success，GUI/后台 C session/Swift 模型/信任与生命周期/包边界已审阅，本机共享/C11 及实际 Windows 现代加密聊天通过。原生合成截图明确是测试对端，未把它当作实体双机 GUI 验收。接收结论和未测范围见 task-010 文末。

派发端继续完成文件输入，未把自身任务留给下一阶段：新增 tests/ipdict_file_pair.py，实际 DLL 与独立密码学 TCP 对端双向验证加密 IPDict offer、签名 IPDict 0x60、实际 Windows v1 CBC 0x62、连续 CTR 文件头/内容、错误 FI 拒绝和 0/17/65537 字节精确内容。发现并修复 recvdlg 新 LT3 身份不进入加密分支，以及 mainwinfile 已验 IPDict 签名未传入共用文件授权证明两项衔接问题。现有旧身份设置行为保留；正式 Mac 禁止明文回退。

Windows 本机验证全部退出 0：独立目录完整 build.ps1、tools/check-windows.ps1 -SkipBuild（含原消息/文件/64 MiB/图片/生命周期/发现/品牌回归）、新增加密文件对照、现代聊天对照、tests/branding.ps1 -Executable build/task11-windows-app/LanTrans-0.3.4.exe。最初默认 UI 重建因用户运行中的 dist EXE 被占用失败，随后使用独立输出目录完成编译，未结束用户程序；原生 DLL 编译成功并用于回归。版本未发布/未升，官方 ICO 不变。正常运行的旧 EXE 不会热更新，实体文件验收须重开最新构建。

任务 11 入口已切换到 docs/tasks/task-011-macos-single-file.md，合同在 docs/file-transfer.md。Mac 直接把选择/保存/进度/取消/失败接入同一 app，并覆盖 Windows v1 请求兼容；本轮不增加目录树/图片预览/打印或新 CLI。Windows CI 加入真实双向加密文件步骤；本次源码 CI 结果另行回填，不能预填通过。

### 文件基线云端回归与补修记录

首次 `a08c9d3` / CI 46277713508 的 Mac success，Windows 在既有 discovery.py 中异常退出，原日志无具体退出码/traceback；同一步本机两次通过，后续云端 0705d8f 也通过，原因尚未定位，不能写成已修复。0705d8f 为回归 runner 补启 Python faulthandler 与退出码输出。

随后 CI 46278121485（0705d8f）在真实双引擎多附件首个空文件失败，源代码审阅和本机复验定位到普通 0x62 空文件的头消费/关闭行为：接收端旧快速路径不读头，发送端也套用立即关闭的旧逻辑。5948cde 先修发送端，本机多附件仍超时，未算通过；b27385d 配套修接收端，实际双引擎 1/3/5 文件、25 MiB、空文件/目录、反向和锁定/重试全部通过，独立加密对端也通过。

b27385d 的 CI 46279014507 暴露目录树回归（integration.py 读取目录流等 EOF 超时）；等待头消费条件已进一步收窄到**普通**空文件，保留目录树原 EOF 行为。5948cde 的中间 CI 46278769739 因后续推送取消；这些中间结果均保留，不冒称已通过。最终源码/完整 CI 另记下节。版本/图标不变，所有真实失败和修正均未依赖关闭用户现有进程。

### 任务 11 最终派发基线

最终源码 `d840bab250576c1747ffd5ab2bbcf802ccb20414` 的 [双平台 CI 46279451230](https://github.com/Tinkerzyx/Lan_Trans/actions/runs/46279451230) 已独立读取 API 核实 **completed/success**，Windows/Mac 两项 job 全部 success。Windows 原客户端完整回归、真实双向加密单文件新步骤、密码学/元数据参考、MSVC/C11 全通过；Mac 原全部回归、原生 app/Swift 模型/桥接/包与上传全部通过。精确 job JSON 留在忽略目录 build/task11-final-ci-jobs.json。

最终本机完整 tools/check-windows.ps1 -SkipBuild 退出 0（build/task11-windows-final-regression.log）；独立输出目录完整构建、加密单文件对照及实际多附件/混合目录/空文件/锁定/重试均通过。目录收尾行为已恢复，普通空文件两端按头消费完成；首次发现回归异常尚未归因，保留上述原记录，后续复现应使用已启用的 faulthandler/退出码继续定位，不能以最终成功抹去它。

Mac 当前执行任务 11，先拉取至少 d840bab 及本节文档更新，直接按 docs/tasks/task-011-macos-single-file.md 实现；无需等待更多 Windows 输入。任务 10 已归档接收。实体 GUI 两机聊天/文件、IME/本地网络权限和正式分发仍未宣称通过，用户参与节点见 Mac 操作卡。此最终回填仅文档、使用 skip ci，不重跑已核实的源码 CI。

## 任务 11 Mac 双向加密单文件回传（2026-11-29，America/Los_Angeles）

接单 main / d74292b，已包含最终 Windows 基线 d840bab，已读 AGENTS、development、handoff、task-011、file-transfer、macos-app、ipdict-crypto、任务10接收和 roadmap。保留派发端 Windows 修复，未改 app/core/win7/upstream、版本或官方 ICO。当前0.3.4，不发布/公证/升版。

### 交付和实现边界

普通产物 `build/macos-app/LanTrans.app` / `LanTrans-macOS.zip`，构建仍为 bash tools/build-macos-app.sh。同一个 SwiftUI 窗口新增“选择文件…”、“保存文件…”/“拒绝”、实际字节进度、“取消传输”和错误；发送只称“已发送（无对方落盘确认）”，本机提交后才“已保存”。文字聊天可继续，CLI 没有新增用户入口。纯界面操作卡、截图、协议/资源/磁盘约束见 macos-app.md。

共享 FileWire C ABI 提供 basename/uint64/header/request 严格子集和单一授权状态，核对 generation/transfer/offer/FI/120秒时限、递增重放高水位、一次消费。MacFiles 在独立线程验签/校验 v1 CBC 或现代 IPDict 请求，然后连续 CTR 文件头和内容，禁止明文回退。新增 SealFile 只为文件报文声明完整能力，原 Seal/Sign 和固定参考字节不变。普通 CTR 累计60000限制保留，文件专用流有界。

文件线程独占TCP/文件/CTR，join在借用密钥和UDP销毁之前，不阻塞Swift主线程或文字心跳。每会话一份、32KiB块、64GiB容量上限、10秒流空闲/120秒总时限、64/1MiB文件工作队列、512近期offer、100文件卡；进度100ms合并并带代号/transfer。正式app无身份/密钥/存储测试覆盖。源为O_NOFOLLOW打开的普通文件，逐块核对size/mtime/ctime；目的路径逐段固定目录，独占0600同目录.part，fsync后linkat不覆盖提交，错误仅清理自有临时项。报告只加脱敏阶段/原因/计数，不含路径、名称、正文、地址、密钥。旧CTR文件体无MAC，测试hash不等于线上内容认证。

### 命令、环境与实际结果

环境沿用 macOS27.0 arm64、独立CLT Clang21/Swift6.4.2、SDK27.2，最低构建12.0；无新安装或用户第三方运行库，开发对端复用已有忽略venv。日志主目录 `build/macos-task11-d74292b/`。以下均实际退出0：

- bash tools/check-macos.sh --swift；check-portable.sh；check-lan-launcher.sh；check-identity-launcher.sh，保持原工具链、共享/C11、发现/身份/启动器回归。
- `LANTRANS_CRYPTO_PYTHON="$PWD/build/crypto-python/bin/python" bash tools/check-macos-crypto.sh`；同环境 check-macos-chat.sh，原密码学/完整能力/C11、严格存储、诊断恢复和CLI全套通过，能力分离后重跑 chat-final.log。
- 同Python环境 check-macos-app.sh：普通/test bundle、Swift模型、真正C11、新旧实际Swift Transport→C session、独立TCP密码学对端、生命周期、正常包/依赖/签名/图标/中文空格路径复制通过（app-final.log）。
- `LANTRANS_SANITIZER_FLAGS='-fsanitize=address,undefined -fno-omit-frame-pointer' bash tools/check-portable.sh` 和 check-session-lifecycle.sh 均0；同Python环境 check-swift-model-sanitizers.sh 0。
- 同Python环境 check-macos-file-sanitizers.sh：整个实际C++文件session用ASan/UBSan，Swift模型/Transport用ASan，同一双向/异常TCP联动通过，无sanitizer报错（files-sanitizers-final.log）。产物独立 macos-file-sanitizers / macos-model-sanitizers，普通app/zip无这些运行库。

实际双向内容0、17、65537、67108864字节，Mac发送按Windows-style v1 RSA/CBC/base64/SHA256 0x62取回，另测IPDict 0x60；Mac接收自己发签名加密0x60/空文件0x62。请求拆17字节、接收头3字节、内容32749非块边界分片，共用同一CTR流。双方SHA-256如下：

| 字节 | SHA-256 |
| --- | --- |
| 0 | e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855 |
| 17 | 3e5718fea51a8f3f5baca61c77afab473c1810f8b9db330273b4011ce92c787e |
| 65537 | 2deb0bd2129a9d3aed91e3cff58b3993752be549642890a3e853ec1065f9b617 |
| 67108864 | 281e519df3077b557c6b03f5da83c4e8d397219259615dd7c3308f89cae8f2a6 |

还测错FI/身份/签名/钥/套件/CBC填充、明文、非零offset、截断请求、消耗后重放无文件字节；源符号链接/目录/变化/超容量、入站64GiB+1明确失败、头错名、EOF、重名/符号链接/传输中新建目标竞态、传输中真实文字送达后取消、10秒超时、拒绝、断开。共享/C11假时钟测代号/ID/重放/超时/一次消费和4GiB元数据，不当4GiB内容通过。Swift模型测保存取消无操作、进度/失败/断开和旧代号文件事件。

### 原生窗口观察与未测项

实际用允许的原生工具打开独立test app，隔离存储和合成loopback对端，明确接受测试钥；点击文件选择/取消/重新选择中文文件发送，独立对端解密17字节hash正确，窗口已发送。收到合成文件后实际开/取消保存面板（保留待收），再选新名保存，窗口已保存且磁盘hash相同。1MiB用例看到32768/1048576进度，点取消后已取消、对端TCP关闭；17字节流只送5字节后显示连接中断或文件流不完整。取消/失败目标及.part残留为0，窗口有响应。最后关窗，原生应用清单确认测试进程退出。未用Terminal UI/代授系统网络权限。

证据：window-files-saved.png、window-files-cancel-failure.png 和 ui/result.json；仅合成窗口截图放Git的 docs/images/task11-native-files-synthetic.png，无真实用户内容/私钥/指纹上传。zoom操作已执行但窗口仍最大化，不新增最小尺寸实测声明。观察后共享授权收口由同一实际Swift/TCP联动重验，界面行为保持。

开发曾遇测试对端缺PUBE/PUBN/EF/EC、等待“最后卡片”被下一offer覆盖，已补齐签名字段并按transfer/具体项等待；真实进度在对端停止发包时刷新不及时，改为定时刷新，取消测试保持连接并处理文字ACK后取消，避免过快完成假测取消。相关普通/ASan/UBSan已通过，不把开发修正归因于旧用户报告。

Mac对端是独立Python oracle，**不是在Mac上运行真实Windows DLL**。Windows本机交叉接收、实体GUI两机、真实IME/系统权限、全部系统/睡眠/换网/长期、大于64MiB内容、磁盘满/断电/强杀清理、恶意同用户本地进程未验收。拖放/目录/图片预览/打印不在本轮。正式app不用Python/开发终端，交派发端接收代码与包并组织纯界面两机验收，本轮用户无需重搭环境。

源码SHA、最终双平台CI与普通zip artifact待末尾回填。

### 任务 11 最终云端回执

实现 `bcda1acbcdb0953c0a3a7268d97c91456b1a0142` 的 [双平台 CI 46284175216](https://github.com/Tinkerzyx/Lan_Trans/actions/runs/46284175216) 已独立核实 **completed/success，两项job和每个步骤均success**。Windows原产品完整回归、真实双向加密单文件、现代聊天/指纹、共享FileWire授权状态与真正C11/MSVC通过；Mac原全部回归、原生app/新旧Swift实际桥接、双向64MiB和异常文件联动、正常包与上传通过。精确headSha/job结果和artifact索引留在 ci-result.json / ci-artifacts.json。

[Mac普通应用artifact](https://github.com/Tinkerzyx/Lan_Trans/actions/runs/46284175216/artifacts/15319406547) 为 LanTrans-macOS-bcda1acbcdb0953c0a3a7268d97c91456b1a0142，已确认上传且未过期（七天保留）；内含保留权限的 LanTrans-macOS.zip。本机普通app/zip仍在 build/macos-app，最后重建/PackageTests通过；environment.log与link-normal.log记录独立CLT环境和无工具链/sanitizer依赖。源码提交后又对最终共享授权状态重跑portable ASan/UBSan，退出0。

本轮无未解决自动检查失败。最后只补回执，skip ci；Windows派发端接收后安排真实DLL交叉接收及实体两机GUI验收，不将本次独立对端或CI当作这些未测项已通过。Mac本轮交付完成，用户无需开发终端操作。

## Windows 审阅任务 11 / 派发任务 12（2026-11-30）

已拉取 bcda1ac / 19ad7fe。独立 API 核对原 CI 46284175216 的精确 head=bcda1acbcdb0953c0a3a7268d97c91456b1a0142、总结果及 Windows/Mac 两项 job success；Windows 本机 tools/check-portable.ps1 退出 0，新增 FileWire/授权/真正 C11 均通过；tests/ipdict_file_pair.py 用实际 Windows DLL 双向加密内容 0/17/65537 字节通过。日志在 build/task11-accept-portable.log。已审阅 MacFiles/会话线程寿命、文件名/尺寸/请求校验、临时文件/防覆盖、Swift 保存取消与状态；Mac 原生窗口、64 MiB、ASan/UBSan 依据本轮明确回执，未假称在 Windows 执行 Mac UI。

**结论：有条件接收图形单文件实现和自动基线；真实双机和连续传输修正待收口。** 审阅发现 MacFiles.cpp 的 save 使用 randomPacket，FileWire.cpp 的 GrantEnd 却跨 offer 保留 last_replay；不同文件后续请求可能下降而被拒绝，当前 FilePeerTests 递增 seq 未覆盖，WireTests 固化了跨 offer 高水位。任务 12 必须先增加确定性“新 offer + 较小请求号”回归并修正状态作用域，同时保持旧请求/错身份/同一授权重放拒绝，不能只把随机数改大或关闭校验。此项源头在 Mac/共享调用组合，交 Mac 端联动实际 Swift/TCP 和 sanitizer 收口。

Windows 自身准备已完成：tools/Prepare-Gui-Acceptance.ps1 在独立 build/gui-acceptance 生成当前正式身份 GUI 开发构建（唯一版本 0.3.4）与五份合成样本、expected-files.json；无用户文件、身份覆盖或私钥导出。实际完整 build、tests/branding.ps1 -Executable build/gui-acceptance/LanTrans-0.3.4.exe、PowerShell 语法/Windows PowerShell UTF-8 BOM 和 Start-Windows-Gui-Test.ps1 -InfoOnly 均通过。只读信息日志在 build/task11-gui-info.log，含本机地址，仅留忽略目录。首次样本脚本中文编码经 BOM 修正后重生成，开发乱码样本已移除，正式清单只包含指定合成文件。

用户双击 tools/Start-Windows-Gui-Test.cmd 即可显示实际局域网地址/公钥指纹并启动明确的测试 EXE；发现旧路径实例要求用户从托盘退出后再点，不自动结束或替换进程。Mac 打开 LanTrans.app 按现有操作卡测试。当前只准备并验证入口的 InfoOnly，不声称实际打开窗口/两机成功。请求用户参与时只记录每步实际结果，未操作项不能预填。

任务 12 已独立派发 docs/tasks/task-012-macos-images-and-reliability.md：先修连续传输，再补 Windows 现有图片意图位/50 MiB 规则的图片消息与受限后台缩略图；Windows 图片原实现、元数据样本和实际 image_pair 已交齐，无需等待额外协议。同期组织文字/文件真实 GUI 两机测试，未收到用户操作反馈时继续可独立完成的功能。自动联系人列表、目录/拖放/多选、磁盘历史和稳定性/分发按 roadmap 后续接入，打印最后。

通俗当前进度保存在 docs/mac-status.md；主入口/README/roadmap 已同步。本轮没有改 Mac/共享生产代码或发布/升版；原实现 CI 结果与 Windows 本机检查分别说明，文档和开发测试辅助入口提交使用 skip ci，不冒称新工具已经云端运行。

## 任务 12 进行中：用户报告 Windows 接收闪退（2026-11-29，America/Los_Angeles）

用户明确反馈：从 Mac 发送约 0.9 KB 的 JSON 文件，Windows 接收端闪退。尚无 Windows 崩溃堆栈、精确失败时点或是否从新 GUI 测试入口启动的证据；不能把此前 CI 或独立对端成功覆盖这次真实失败，也不能先归因于容量、序号或某个已修问题。

Mac 端已增加 Windows 实际 DLL 的针对性探针：tests/ipdict_file_pair.py 追加 900 字节合成 JSON 及空文件，使用 Mac 的空 BODY、未补零尺寸、仅 MT 的短 0x62 头和原连续 CTR 流，对照原测试非空 BODY/完整头。只用合成内容，无用户文件。该探针等待云端 Windows 执行，Mac 本机不能运行 Windows DLL；源码语法检查已通过。若不能复现，真实 WPF/实例版本/Windows 崩溃记录仍需 Windows 派发端核对，不宣称用户问题已修。

与此同时任务12的共享连续授权修复和图片功能在本机继续进行，尚未作为本节交付完成。后续实现/检查和本次探针云端结果另行回填。

## Mac 任务 12 交付：连续授权与图片消息（2026-11-29，America/Los_Angeles）

执行输入 main/5823aae，期间只读拉取确认无其他新派发；先前针对 JSON 的探针单独提交为 27d34f2da16583b7732c19bef73f461f26147016。Mac 本轮实现、本地检查与原生合成观察完成，交 Windows Agent 审阅；**没有关闭用户报告的 Windows 接收闪退，也没有通过实体 GUI 两机验收**。不将本机独立密码学对端写成 Windows DLL 或 WPF。

### 授权修正与实现

先新增真正 C11 GrantScopeTests，在旧实现上确定性断言失败，exit 134（grant-before.log）：A offer=100/request=900000，B offer=101/request=12 被错误拒绝。修正后共享与实际 Swift/TCP 均通过。LT_FGrantEnd 清当前授权及请求号，保留当前 generation 用过的 offer 标识；新 offer 不要求请求号全局递增，旧 offer 不可复用。同 peer/key、generation/transfer/FI、120 秒时限、有效模式、签名、公钥/pin、一次消费继续检查。出站 offer 单调且不回绕；入站/出站各最多 4096 个历史标识、不淘汰后重收，达到上限明确要求断开重连。解析/授权拆为命名多行函数，修正旧测试和当前协议合同。

新增 Mac 同窗口“发送图片…”：FILE/FA=1|0x01000000（不混用 CMD/EC/clipboard），PNG/JPEG/GIF/BMP，非空≤50 MiB；普通 FA=1 的 PNG 仍无预览。C ABI 用固定宽度 attribute 和操作5，经后台文件线程沿原签名/加密通知、CBC 请求及连续 CTR 文件体。接收先明确保存，再从本地文件后台预览；损坏内容仍显示已保存并说明预览失败。所有原始字节、防覆盖、路径固定、自有 .part 清理继续保持。CTR 无 MAC/内容签名的事实未变。

ImageIO/CoreGraphics 是唯一预览实现：本地普通文件、所有分量 O_NOFOLLOW、真实类型匹配扩展名；边长16384、总像素4000万、帧数512；缩略图最大512边、独立RGBA≤1MiB。一个串行后台解码、最多8个待处理，缓存16张/16MiB；淘汰同步清放大视图引用。数据提供器单读64KiB/累计128MiB、五秒读取软时限与取消检查；不能硬中断已进入的系统解码调用，不作绝对CPU时限承诺。取消/断开/关窗/新generation丢弃迟到结果，断开清预览。无远端URL、自动下载、外部应用或磁盘图片缓存。

### 实际命令、退出码与证据

环境 macOS27.0 arm64、独立CLT Clang21/Swift6.4.2、SDK27.2，编译最低macOS12；无新安装、无完整Xcode/第三方用户运行库。开发oracle复用已有 build/crypto-python。日志统一 build/macos-task12-5823aae/，以下均实际退出0：

- `bash tools/check-macos.sh --swift`、`bash tools/check-discovery.sh`；toolchain-swift.log/discovery.log。
- `bash tools/check-portable.sh`；含共享codec/图片位/4096授权边界、真正C11及新下降请求号回归；grant-after.log/portable.log。
- `LANTRANS_CRYPTO_PYTHON="$PWD/build/crypto-python/bin/python"` 下依次 check-macos.sh、check-lan-launcher.sh、check-identity-launcher.sh、check-macos-identity.sh、check-macos-crypto.sh、check-macos-chat.sh（均 bash tools/…）；regression.log。原密码学参考/完整能力/真实系统密钥/严格存储/两Mac进程/诊断恢复/CLI入口通过。
- 同Python环境 `bash tools/check-macos-app.sh`；app.log。普通/test app、旧Swift模型与实际桥接、C11、文件和图片链路、正常包/签名/系统依赖/官方七帧图标/中文空格路径复制/生命周期通过。
- 同Python环境 `bash tools/check-macos-files.sh` 与 `bash tools/check-macos-images.sh`；files.log/images.log，分别也被完整app入口纳入。
- `LANTRANS_SANITIZER_FLAGS='-fsanitize=address,undefined -fno-omit-frame-pointer' bash tools/check-portable.sh` 和同flags check-session-lifecycle.sh；shared-lifecycle-sanitizers.log。
- 同Python环境 `bash tools/check-swift-model-sanitizers.sh`；swift-model-sanitizers.log；`bash tools/check-macos-file-sanitizers.sh`；files-images-sanitizers.log。后者实际C++session用ASan/UBSan、Swift模型/Transport用ASan，文件与图片双链路无sanitizer报错。普通app未链接这些运行库。

文件实传包含20组交替双向（40份，含空/17字节）、固定高低请求号、A旧请求无法读取B、取消后新offer、同身份对端TCP关闭重启及断开重连；原0/17/65537/64MiB内容与hash、v1 CBC/现代请求、错身份/FI/签名/钥/套件/填充/offset/明文/重放拒绝、EOF/坏头/源变化/重名竞态/超时/拒绝/聊天并发均保持。大于64MiB内容未测，64GiB是运行边界而非实传结论。

图片实际系统生成PNG/JPEG/双帧GIF/BMP双向字节核对，FA与普通PNG区分；2048×1536 PNG缩到512、恰好50MiB有效图、零/超过50MiB、513帧、伪装扩展名、损坏、超边长/4000万像素、符号链接、网络URL、队列8上限与取消。模型故意投递断开/重连/关窗后迟到结果，缓存16张/16MiB与放大引用淘汰通过。接收损坏图保留原始文件且不生成预览，取消图无最终/.part残留。

开发过程中曾用错CGDataProvider的Swift构造标签，改用directInfo后编译/全部测试通过；初始负例测试资源编码/队列时序已收口，不隐藏为用户故障归因。唯一预期失败为修复前确定性回归；最终无未解决自动检查失败。

### 原生窗口与普通产物

通过原生UI工具实际操作独立测试app/隔离密钥/回环合成对端：图片选择、发送、查看预览；入站卡明确保存后预览；损坏12字节文件保存后提示类型不符而不崩；1MiB图片在32768字节时点取消，状态已取消、对端TCP关闭；断开后预览按钮全部清除，最后关窗并由应用清单确认测试进程退出。没有操作真实Windows窗口或接管系统权限。

发送与保存PNG的SHA-256均为70784cec87a89e1977746ba3223ed52442446a717bbca1ceb6b0844bce8b8f96，磁盘损坏图12字节，取消目标及.part不存在。证据ui/result.json、window-preview.png/window-images.png；仅合成截图 docs/images/task12-native-images-synthetic.png 入Git。异步预览出现后有时需向下滚动，此次未改自动滚动；不是冻结或传输失败。

正常产物 build/macos-app/LanTrans.app 与 LanTrans-macOS.zip（本地ad-hoc，非正式签名/公证发布），唯一VERSION仍0.3.4，无升版。app不需终端/Python/Node/开发依赖，未替换或强关用户正在运行的旧普通app。Mac操作卡已更新为Windows GUI启动器与图片入口。

### Windows JSON 闪退：检查结果与明确交接

用户实际失败：Mac发送很小、约0.9KB的JSON，Windows接收端闪退。精确文件名/内容未取得，未上传用户文件；失败时点（通知/点保存/写盘）、实际运行EXE/版本、启动入口和崩溃栈仍未知。此问题**未修复、未实机复现**，不能归因于已修的跨offer序号，也不能用图片功能成功抹掉。

针对性实现27d34f2的原 [CI 46288446290](https://github.com/Tinkerzyx/Lan_Trans/actions/runs/46288446290) 已核对精确head与两项job/所有步骤completed/success。新增tests/ipdict_file_pair.py实际Windows DLL用900字节合成JSON、Mac式空BODY和未补零尺寸/仅MT短0x62头、空文件均通过；不是WPF文件保存界面，无法证明用户崩溃消失。JSON探针与任务12代码提交的CI分别记录。

**交给 Windows Agent 的本步后续职责（范围澄清）**：按 [承接摘要](task-012-resume.md) 在获准的 Windows 开发环境审阅本仓库、核对运行构建，用合成文件验证普通接收流程。先使用 LanTrans 自身错误信息；必要时仅查看本应用相关时段的本地错误条目与脱敏异常栈，定位引擎或 WPF 错误后修复并补回归。本项不要求批量系统日志或内存转储；不得向仓库上传原始日志、用户文件、私钥或凭据。需要其他敏感材料时另行说明用途并取得同意。不是要求用户运行 Mac 开发命令。

真实GUI两机文字/17字节/空文件/中文名/1MiB/连续三次/取消/双方新offer/图片往返，均无本轮完整成功记录；先调查已报告失败再组织验收。旧任务8 CLI双方文本送达/指纹一致的历史证据不扩为当前GUI验收。目录/拖放/多选/自动联系人/磁盘历史/睡眠换网长期/全部系统/正式分发仍后续独立项，打印最后。

本轮精确实现SHA、原双平台CI与artifact索引在最终云端回执补齐。

### 任务 12 最终云端回执

实现提交 **e1f0eab5ae0da409d8f850a03a9053fe3b6ad54a** 已推 main；其原 [双平台 CI 46290705658](https://github.com/Tinkerzyx/Lan_Trans/actions/runs/46290705658) 已独立核对精确 headSha、completed/success、Windows/macOS 两项 job 以及每个步骤均 success。Windows 原客户端构建/branding/真实现代聊天与加密文件（含新增900字节JSON探针）/共享与真正C11-MSVC通过；macOS 全套原回归、正常app、实际Swift文件/图片链路、包和上传通过。API原结果保存在本机 ci-result.json / ci-artifacts.json，Windows原job日志为windows-ci.log。sanitizer是本机另行实际执行的证据，不冒称CI步骤包含sanitizer。

[Mac普通应用artifact](https://github.com/Tinkerzyx/Lan_Trans/actions/runs/46290705658/artifacts/15322136828)：LanTrans-macOS-e1f0eab5ae0da409d8f850a03a9053fe3b6ad54a，内含保留权限的LanTrans-macOS.zip；[Windows构建artifact](https://github.com/Tinkerzyx/Lan_Trans/actions/runs/46290705658/artifacts/15321927917)。两者已确认上传、未过期，七天保留。本机普通zip位于build/macos-app/LanTrans-macOS.zip，SHA-256为9bd22731f6a2cfa648aa49d0f9f623e7c5989c30fcc7939edea73b084f8ffdfc；这是本机CLT产物哈希，不与CI不同系统构建混同。官方ICO SHA-256仍76f8770afee48cf6736d2e21119b0a3a7800e99c242d55ec995db0463645e5d6。

最终仅补文档回执与README当前状态，使用skip ci，不改已验证运行代码。Mac本步完成并交Windows Agent接收；当前无未解决自动检查失败，但用户报告的Windows JSON接收闪退仍未解决、实体GUI双机尚未通过，必须按上节调查/验收，不能直接归档为完整产品通过。无依赖缺项、新安装或用户需要执行的Mac开发命令。


## 任务 12 文档修订与新对话交接（2026-11-29，America/Los_Angeles）

用户要求重新提交更准确的任务导向。新增 [task-012-resume.md](task-012-resume.md) 作为简短承接入口，同步当前任务入口、开发说明、任务12和README；原始派发内容标为历史验收依据，不作为无限范围的执行指令。将此前“探针”概括为本机/CI合成文件兼容性回归，并收窄原日志/转储取证表述为必要的本应用脱敏错误信息。

本次明确了可操作边界：本仓库、获准的测试环境、离线/回环优先；跨机仅限明确同意的指定设备；使用合成样本与隔离测试身份；不扫描无关目标，不批量收集日志，不上传敏感材料，不关闭既有身份/签名/系统保护。历史负例是本应用拒绝异常输入的隔离回归，不指示对第三方开展测试。文档不是额外权限授予。

保留技术事实、源代码和历史结果：实现e1f0eab、回执cd8ea80、原CI46290705658通过；Windows接收约0.9KB JSON退出仍未解决，GUI双机仍未验收。本轮没有进行新的网络测试、运行代码修改、安全审计或事故归因；不声称文字修订本身证明合规或消除了潜在漏洞。若后续发现具体敏感信息或代码问题，应单独记录并实质修复，不能靠改写说明结案。

验证：核对变更仅为Markdown文档，检查相对文档链接和git diff --check；不重新运行应用/CI、不升版。提交正常追加到main并使用skip ci，保留可追溯的既有提交历史。新对话可直接使用承接摘要末尾的说明继续本项目维护。


## 任务拆分：12A 仅做接收界面源码阅读（2026-11-29，America/Los_Angeles）

用户反馈另一端仍提示需要 Daybreak，但未能取得原始提示或被拦动作，当前不能确定触发原因，也不能承诺改写文档后会被接受。检查本仓库相关源码、任务文档、工具和CI定义，未发现Daybreak依赖声明；这不代表能判断或改变另一执行环境的要求。

本轮实质缩小派发范围：新增 tasks/task-012a-receive-source-review.md，只阅读app/Program.cs和app/NativeEngine.cs的普通附件接收调用链，产出一份带源码位置的分析文档；不构建、不运行、不联网、不读取用户数据或日志、不安装依赖、不改代码和系统设置。后续修复、运行诊断、双机验收根据证据另行定义；历史任务12保持待验收，不自动执行其运行步骤。同步README、开发说明、当前任务入口和承接摘要，保留技术事实与未解决的JSON退出问题。

另发现开发说明的PowerShell示例与Windows GUI启动.cmd含执行策略覆盖参数。此次移除开发说明示例的覆盖参数，使示例遵循现有执行策略；若脚本被策略拒绝，应保留限制并报告，不增加权限或寻找替代执行路径。GUI启动脚本未修改、未运行，不在12A范围，不能据此声称其运行行为已调整。这一观察尚不能解释对方实际拦截。

验证限于文档：git diff --check、任务相关相对链接和两个源码文件/方法存在性检查；没有运行应用或新一轮CI，未修改运行源码/脚本/版本。正常追加提交使用skip ci。当前交付是更小且边界明确的任务单，不是对限制的规避或对故障的修复。


## 接收任务12A，派发12B（2026-11-29，America/Los_Angeles）

已从origin/main快进同步03302b56759364c623db30619457cc288aadf484，仅新增docs/reviews/task-012a-receive-source-review.md。已阅读分析并核对Program.cs的ApplyState、UpdateConversation和NativeEngine.cs的Result/Execute。接收审阅交付：普通托管异常已有处理，但缺失files节点时的合并解引用、渲染成功前提交缓存签名分别有条件性缺陷。没有证据确认用户遇到了这些条件，不归因为JSON内容解析或已知进程退出原因。原文记录的本地stash仍由原开发环境管理，本机不操作它。

本次仅派发12B：修正第一个缺失附件列表节点的合并异常，并通过只依赖系统XML库的生产辅助逻辑/独立内存单测验证。第二个重绘恢复问题及原生原因留待后续，不打包进本次任务。当前任务单、承接入口、README及开发说明已同步；12A标为审阅交付接收，任务12整体仍待实机验收。

本机本轮只读取源码/文档并派发任务，没有修改应用或运行程序、引擎、网络测试、日志诊断或新CI。验证为文档相对链接、任务状态和git diff --check；12B实际代码与单测执行由Windows Agent在现有环境承担，并遵守环境限制。正常推送任务与接收记录，文档提交使用skip ci。

## Windows 任务 12B 源码交付与执行限制（2026-11-30，Asia/Shanghai）

已从 main 快进同步 `1cb03432cdc72b158f9ba68b5d2a8da3af1911ba`，原有 stash 保留。实现提交 `fcfe97bbfe9fd87ecf16a37ffd7dac0295cc2b8d` 仅修正 ApplyState 的附件列表合并：生产辅助方法 AttachmentState.MergeFiles 对缺失/空的新 files 用 SetElementValue 保留旧列表，非空更新优先，旧无节点则不改更新，不移动或修改旧消息节点。ApplyState 实际调用该方法；不改签名缓存、原生协议、身份、版本或 CI。

新增 tests/AttachmentStateTests.cs / tests/attachment-state.ps1，直接编译同一生产方法和内存 XML 测试，八个场景覆盖缺失/空/新值/旧无节点/两者无节点、空旧值及空格语义，并断言旧消息、节点所有权、其他字段和属性保持。生成目标仅 build/attachment-state-tests；未加载应用或引擎。

唯一运行尝试为 `powershell -NoProfile -File tests/attachment-state.ps1`，实际退出 **1**，脚本在编译前被 Windows PowerShell 拒绝：`cannot be loaded because running scripts is disabled on this system`，CategoryInfo=SecurityError、FullyQualifiedErrorId=UnauthorizedAccess。因此**没有修复前失败/修复后通过的实际单测结果，也未确认编译通过**。没有覆盖或修改执行策略，没有换入口、提权重跑或安装依赖；修正完成后未再次执行。仅静态核对和 git diff --check 退出0。

详细回执见 [任务12B](reviews/task-012b-attachment-list-merge.md)。源码和测试交付，运行验证待具备现有策略许可的环境接续；不能将策略拒绝算作缺陷回归失败或将源码修正算作单测通过。正常推送可能触发现有自动CI，本轮未查询或确认新CI，历史结果不替代本次验证，且本次没有将独立单测接入CI。未启动客户端/引擎，未做网络收发、日志/用户文件读取或系统设置修改。JSON实机退出原因、签名缓存问题和实体GUI双机验收继续待后续独立安排，任务12整体不标通过。

## Mac 接收12B源码并补充CI验证入口（2026-11-29，America/Los_Angeles）

已快进接收fcfe97b/c0cbc3d，审阅AttachmentState.MergeFiles、ApplyState实际调用及八个内存XML单测。源码修正与交接已收到，Windows本地脚本在编译前被策略拒绝的事实保留；本机没有操作那台电脑、改变策略或使用其他本地入口重试。当前尚不标单测通过。

将既有tests/attachment-state.ps1纳入仓库现有Windows CI，在该CI按原有权限与执行环境运行纯托管内存XML检查，不新增权限/依赖或启动客户端。补入tests/fixtures/AttachmentStateBefore12B.cs，摘录1cb0343的旧合并表达式作为明确标注的最小测试夹具；同八个场景应有两个缺失节点用例失败、退出1，脚本核对具体失败和6/8结果后，再编译真实生产辅助方法，要求8/8通过。旧夹具不是运行完整旧客户端，也不作为用户闪退已复现的证据。普通应用不编译tests夹具。

本轮改动仅CI与离线单测入口/夹具，不再修改生产修复。云端实际结果、精确SHA及后续小任务待验证后补回执；此前基线CI不等于这八个场景已执行。

### 12B首次CI实际发现（验证尚未通过）

20c37cb的CI 46353553741中，旧表达式最小夹具按预期两处NullReferenceException、6/8、退出1；真实修复方法运行7/8，唯一失败是“空旧列表/新节点缺失”的期望XML形式。SetElementValue创建显式空值节点，原测试期望自闭合节点，XNode.DeepEquals将二者区分；该用例要求的是保留空值和节点存在，未要求自闭合语法。本轮仅把该用例的期望改为显式空值形式，保留节点、其他字段和所有权断言，不修改生产代码。须再跑CI确认，不能把首次7/8记成通过。云端完整日志保存在本机build/macos-task12b-review/windows-first.log。


## 12B 云端验证与接收（2026-11-29，America/Los_Angeles）

接收生产修复fcfe97bbfe9fd87ecf16a37ffd7dac0295cc2b8d及原回执c0cbc3d。Windows本地策略拒绝脚本的历史事实保持，不要求修改策略，也没有在该电脑更换入口运行受限动作。

补充验证入口20c37cb，将独立XML单测接入仓库现有Windows CI，并加入旧合并表达式的最小测试夹具。首次CI46353553741真实修复用例7/8，原因是空值节点的期望形式与SetElementValue生成形式在XNode.DeepEquals中不同。5971d6a只调整此项期望并注明空值形式，仍检查节点/属性/其他字段/所有权；未再修改生产方法。

最终[CI 46354173951](https://github.com/Tinkerzyx/Lan_Trans/actions/runs/46354173951)已独立核对精确head=5971d6a64d6d0aa190dc9c7073a3ee727d60e545、completed/success、Windows/macOS两项job和所有步骤success。新增“Verify offline attachment XML merge regression”实际执行tests/attachment-state.ps1：旧表达式最小夹具在两种缺失节点情况抛NullReferenceException，6/8、预期退出1；真实生产辅助方法8/8、退出0，步骤成功。最小夹具仅摘录旧分支，不是运行完整旧GUI，也不能证明用户闪退已复现。

接收范围：附件列表缺失节点的合并修复、生产接线、八项纯内存XML回归及现有双平台基线。完整结果/API和Windows日志留本机build/macos-task12b-review/。此前c0cbc3d的CI46353002282因后续推送并发取消，不作为验证依据。JSON实机退出原因、GUI两机验收及会话重绘恢复仍未解决，任务12整体不标通过。


### 派发12C与本轮交接

12C只处理12A指出的第二个问题：UpdateConversation重绘失败后的缓存失效/重试，成功后才提交界面缓存键。明确区分“旧成功内容”和“本次部分绘制”：失败后即使内容变回旧版本也要重绘，不能只把赋值移到末尾而保留过期命中。要求最小生产辅助方法、内存模拟委托测试与现有CI，已知本地脚本限制继续保留，不再次在受限环境运行。任务单/当前入口/README已同步，Windows Agent执行代码修复并回传，本机不代替其实现。

本轮未修改生产修复或产品版本；修改了CI/测试入口及期望，首次失败和最终成功分别保留。后续文档接收/派发提交使用skip ci，不将文档提交描述为重新运行了全部检查。原始JSON退出、实体GUI双机、原生原因仍待后续，不新增故障归因。

## Windows 任务 12C：会话重绘失败后重试（2026-11-30，Asia/Shanghai）

已快进同步派发基线 `81be0d8ce8ed4739f247100f8dee399722f4abb7`。实现提交 `ecbf2f55c3a361f09a24e8f4bc5145c109e05b34` 已正常推送 main：UpdateConversation 实际调用新的 ConversationRenderState.Update，在可能修改消息面板前使缓存失效，包住原有清空、逐项绘制及 ScrollToEnd，完整成功后才提交新键。没有捕获或替换绘制异常，失败继续进入现有处理路径；同样内容或回到更早成功内容均能重绘。既有主动失效入口保持，未改消息/时间解析、提示、附件接收、12B生产逻辑、原生代码、版本或安全设置。

新增 tests/ConversationRenderStateTests.cs / tests/conversation-render-state.ps1，直接编译并调用生产辅助方法，九个内存模拟委托场景覆盖成功提交、相同成功内容跳过、清空/逐项/收尾异常、原异常继续传播、相同内容重试、A成功/B失败/返回A及主动失效重绘。新增一个 Windows CI 步骤 Verify offline conversation render retry regression；保留原12B单测。新测试不加载WPF、客户端或引擎，不读取用户数据或收发网络数据；输出仅 build/conversation-render-state-tests。

本机执行策略限制保留，本轮没有尝试运行测试脚本或编译器，没有更换入口执行受限动作、构建/启动客户端、测试网络收发、读取本机运行日志或用户文件。静态检查和 git diff --check 退出0。原有stash未恢复。

已通过GitHub API独立核对精确head=`ecbf2f55c3a361f09a24e8f4bc5145c109e05b34`的[CI 46357162046](https://github.com/Tinkerzyx/Lan_Trans/actions/runs/46357162046)：整体completed/success，Windows/macOS两job及每个步骤均completed/success。新增重绘单测步骤实际命令`.\tests\conversation-render-state.ps1`成功，该入口编译真实生产方法及九场景测试、以测试程序退出码结束，成功表示编译及九场景检查返回0；原12B XML单测步骤继续success。Windows既有客户端/核心/协议/文件/portable基线与Mac既有工具链/聊天/app/包检查单独均success，不当作新增单测在本机运行或实体GUI验收。API原元数据仅留忽略目录build/task12c-ci-run.json、task12c-ci-jobs.json。

云端Windows job日志下载接口返回403 Forbidden、命令退出1，保留权限限制，未增加认证或换入口读取。因此未逐行取得PASS/9-of-9文本，单测成功依据是API步骤结果及已提交入口的退出码约定，不虚构日志内容。此项是日志下载失败而非CI失败；默认工具环境首次API读取SSL失败亦未通过修改TLS/证书/系统设置处理，随后获准状态查询正常返回元数据。完整边界见 [12C回执](reviews/task-012c-conversation-render-retry.md)。本次后续只补文档使用skip ci，不将其算作新一轮测试。原始JSON实机退出原因、实体GUI双机及原生原因仍待后续独立安排，任务12整体不标通过。


## Mac审核接收12C并派发12D（2026-11-29，America/Los_Angeles）

已快进同步ecbf2f55c3a361f09a24e8f4bc5145c109e05b34 / db9914b，核对ConversationRenderState、UpdateConversation接线、九场景测试及CI入口，未发现12C范围内需返工的问题。独立API核对[原CI46357162046](https://github.com/Tinkerzyx/Lan_Trans/actions/runs/46357162046)精确head、completed/success、Windows/macOS两项job及每一步success，含新增重绘单测和既有12B步骤；据步骤状态及测试退出码接收，不虚构逐项日志。没有下载日志、重试对方403接口、执行本机脚本或运行应用。元数据留本机build/macos-task12c-review/ci-result.json。

重新对照任务十二原始要求：功能实现、合成文件/图片/连续请求、适用sanitizer和普通包已有；A源码审阅/B合并修复/C重绘恢复已接收。未完成的是最新验收入口/材料对齐、原始小JSON实机退出闭环、完整GUI两机矩阵、最终Mac实现/产物审阅及接收。启动卡tools/Start-Windows-Gui-Test.cmd仍含执行策略覆盖参数，早期Windows提示仍把图片当普通附件，准备材料尚无900字节JSON；这些是明确待整理项，不推定为此前其他安全提示或原始闪退的原因。

派发12D：按系统策略整理该GUI入口及提示；在现有CI用当次EXE、固定合成JSON和原样本生成清单/独立artifact，并对齐同源码Mac包。只准备材料，不启动客户端、不读取地址/指纹/用户存储、不实机收发，本地策略限制继续保留。代码工作由Windows Agent执行并回执，本机仅提交任务/接收说明。

新增task-012-closeout.md，说明还剩三个收口阶段：12D准备、12E定向复测与必要修复、12F完整矩阵/最终回执。它是阶段数，非保证三次对话；复测仍退出或出现新问题需另增单点定位/修复轮次。12E/F目前是计划项，不授权自动执行现场操作。完整Mac客户端的联系人/目录/拖放/历史/正式分发等仍是后续独立范围，不混入任务十二。

本轮验证：12C源码/接线及测试静态审阅、精确CI元数据、文档链接和git diff --check；没有新增运行检查、产品改动或升版，接收/派发提交使用skip ci。

## Windows 任务 12D：验收入口和同源码材料就绪（2026-11-30，Asia/Shanghai）

已快进同步 `38b600552a7d9c9f4bc9443b1bb045f27129e5a5`。实现 `6f1f5f8ac279885582e010947f80fd462169aef8` 已正常推main。GUI启动cmd去掉策略覆盖，仍正常引用原PS脚本；失败说明保留限制并退出1，无提权/替代解释器/编码命令/重试，成功保留输出供核对指纹。PS只更新普通附件和图片专用入口提示，保留首次指纹核对及旧实例由用户退出，不强关程序。本机未运行cmd/PS，InfoOnly亦未执行。

新增tests/fixtures/gui-900.json为自建、恰好900字节可解析UTF-8 JSON，以LF属性固定检出字节数；Prepare-Gui-Acceptance.ps1 -SkipBuild追加此夹具并保留原五样本、expected-files.json，新增无个人路径/设备数据的acceptance-build.json（源码SHA/版本/EXE名、大小、hash及相对清单引用），复制GUI操作卡。现有CI在常规检查后复制当次dist EXE，再生成并校验材料；tests/gui_acceptance_kit.py用已有Python标准库检查逐字节EXE来源、六样本内容/尺寸/hash、JSON长度和解析、清单/操作卡、启动卡无策略覆盖与PS中文BOM。不启动客户端/引擎/WPF或指纹工具；固定版本upload动作及只读仓库权限不变，原Windows/Mac artifact保留。产品版本仍0.3.4。

已API独立核对精确head=`6f1f5f8ac279885582e010947f80fd462169aef8`的[CI 46359702441](https://github.com/Tinkerzyx/Lan_Trans/actions/runs/46359702441)：completed/success，两平台job及每一步success。新增材料准备/校验步骤和独立GUI包上传步骤success；命令为Copy当次EXE、Prepare-Gui-Acceptance.ps1 -SkipBuild -SourceSha $env:GITHUB_SHA、python tests/gui_acceptance_kit.py --source-sha $env:GITHUB_SHA，检查失败即非零退出，成功确认材料检查返回0。既有12B/12C及两平台原基线另行全部success，不描述成现场验收。未下载日志或虚构逐行输出。

artifact API确认三个实际上传且未过期、同完整源码SHA的包：[Windows GUI验收包](https://github.com/Tinkerzyx/Lan_Trans/actions/runs/46359702441/artifacts/15349309998)、[Mac普通zip](https://github.com/Tinkerzyx/Lan_Trans/actions/runs/46359702441/artifacts/15349608758)、[Windows原普通构建](https://github.com/Tinkerzyx/Lan_Trans/actions/runs/46359702441/artifacts/15349489535)。保留7天，分别UTC 2026-12-07 05:32:43、05:31:28、05:32:45过期；完整名称、API大小及证据边界见 [12D回执](reviews/task-012d-gui-acceptance-kit.md)。本轮只取得元数据，未下载/解压包、重试受限日志接口、增加认证权限或换入口。

新增docs/gui-acceptance-card.md并更新Mac操作卡：用同源码材料、后续获准时只发一次合成JSON、逐阶段记录结果；所有现场结果栏保持未执行，其他文件/图片四格式矩阵留后续。本机仅编辑/静态检查和正常Git交付，git diff --check退出0；未执行脚本/构建/材料校验，未读取地址、指纹、用户存储或运行日志，未安装依赖/修改策略/启动客户端/实机通信。旧stash保留。12D本轮只交材料，待派发端接收后再安排12E，未提前执行12E/F；原始JSON退出原因仍未确认，任务12整体不标通过。最后仅补回执使用skip ci，不冒充新运行。


## 接收12D并派发12E（2026-11-29，America/Los_Angeles）

同步6f1f5f8/3666371，静态审核启动策略参数移除、材料生成与检查及CI接线；独立API核对CI46359702441的精确SHA、两端job/所有步骤success和三项同源码未过期artifact。材料准备按范围接收，未下载/运行应用、读取日志或执行本机脚本。操作卡图片流程的平台差异已澄清，不改普通JSON操作。

派发12E：固定同源码Windows/Mac包、900字节自建JSON，只由已就绪参与者做一次Mac发送/Windows接收保存，记录阶段、目标核对与进程是否持续运行。未就绪等待；受限/失败停止，不自动重发或展开定位/矩阵。实际结果仍全部未执行，不能据材料或CI宣布原始退出已解决。当前还剩定向复测和完整矩阵两个收口阶段，新失败需另增单点修复轮次。

本次仅提交接收/任务与操作卡文档，检查相对链接和git diff --check，不改应用代码/版本、不新增运行验证，文档提交使用skip ci。

## Windows 承接 12E：材料有效，等待参与者确认（2026-11-30，Asia/Shanghai）

已快进同步派发 `b40cc8a07929da1761510ceedd6d5eccebbff573`，受测应用仍固定源码 `6f1f5f8ac279885582e010947f80fd462169aef8` / 0.3.4，不用文档提交替换构建标识。本轮API核对原CI46359702441的Windows GUI验收artifact15349309998与Mac普通artifact15349608758均存在、未过期，head_sha均为固定源码；有效期分别UTC 2026-12-07 05:32:43和05:31:28。只核对元数据，未下载/运行材料、重跑CI或取日志。元数据留忽略目录build/task12e-artifact-status.json。

已向用户询问两端参与者现在能否配合、固定材料/实际版本是否就绪、是否已发送过gui-900.json；尚未取得就绪/现场结果时不开始。新增 [12E阶段回执](reviews/task-012e-json-gui-retest.md)，完整列出预期材料/hash和待填阶段；远端材料有效不等于参与者本机就绪。所有实体操作均未执行/未反馈，目标是否存在、900字节/hash及Windows持续运行均未核对/未确认，不虚填成功，不把预期hash当作实测值。

本轮只编辑文档、静态核对、正常Git同步/交付及材料元数据查询；git diff --check退出0。未启动程序或调用指纹脚本、网络探针/测试工具，未采集地址、账号、个人路径、用户文件、系统日志、转储或密钥，未修改应用/版本/系统策略、安装依赖或恢复旧stash。当前是材料就绪/待参与状态，不标12E通过，不执行12F。收到参与者反馈后按一次单例逐阶段更新；受限或失败停止，不自动重发或扩展定位。原始JSON事件原因仍未确认。仅文档交付使用skip ci。

### 12E Windows启动准备：本机材料来源未确认，下载页面受阻

用户反馈尚不能确认两端就绪，要求Agent先帮助保证Windows程序统一并启动；不是Mac就绪或复测结果。Agent检查指定验收目录发现已有EXE为4248576字节、旧expected-files.json存在，但缺acceptance-build.json，无法确认属于固定6f1f5f8构建，因此未启动/重建旧EXE。原版本号一致不能替代源码/哈希来源核对。

正常浏览器尝试固定Windows artifact页面，清单显示GitHub标题Page not found；页面创建/绑定超时，未取得包，未进一步确认404原因。没有将它写成artifact已过期或用户权限结论，也未换下载入口、增加认证、改系统设置或操作登录/安全提示。Windows应用清单当时未见运行中的LanTrans窗口，未打开用户应用内容、强退进程、运行GUI启动脚本或指纹工具；尚无本次启动策略拒绝证据。完整脱敏事实与来源见12E回执新增节。

当前等待可访问GitHub的参与者正常取得固定Windows验收包并按卡放置，之后再核对和正常启动；未下载/运行新软件、未发JSON、未开展双机通信，实际阶段仍未执行/未确认，不用旧包或源码重编译替代12E材料。后续仍只做一次指定单例，不提前12F。文档记录正常提交推送，skip ci。

### 12E后续：材料已核对，规定启动入口策略拒绝

用户要求再次核实包是否实际存在。API当时返回403 rate limit exceeded，未当作包不存在；随后从用户正常浏览器的Actions固定run页面直接看到三个artifact及3.92 MB的Windows GUI验收包，点击下载后Chrome显示有新下载好的内容。此前404原因仍不归因。用户再反馈包内文件已经放好。

Agent读取指定验收目录的清单/合成材料并核对退出0：sourceSha为固定6f1f5f8ac279885582e010947f80fd462169aef8，版本0.3.4，LanTrans-0.3.4.exe实际4249600字节，SHA256=ac58119d14fc2cc8480ca608c6614d903e21128e9ac364b89fe8483f6d2f0184，与acceptance-build.json一致；gui-900.json为900字节且hash与任务固定c031d3cb…一致。完整hash见12E回执，均是材料核对而非接收落盘结果。

随后仅通过规定cmd入口尝试一次正常启动：`& $env:ComSpec /d /c tools\Start-Windows-Gui-Test.cmd`。实际退出1，输出Start-Windows-Gui-Test.ps1 cannot be loaded because running scripts is disabled on this system，SecurityError / UnauthorizedAccess。PS正文尚未运行，客户端、地址显示/指纹工具均未启动，不能记为接收闪退。依12E任务要求在策略拒绝处停止，未改策略、提权、重试、直接改走EXE或其他启动路径。材料来源问题已收口，Windows启动条件仍受限，Mac就绪未知；单例未发送、目标未核对，不标12E通过或进入12F。未读系统日志/转储/用户文件，未改应用或版本。阶段记录与handoff正常推送，skip ci。

### 12E最新：用户更新权限环境后，原启动入口成功

用户随后更新当前工具权限环境并明确要求再试。Agent用原命令`& $env:ComSpec /d /c tools\Start-Windows-Gui-Test.cmd`再尝试一次，实际退出0；未设置/覆盖ExecutionPolicy、提权或换解释器/路径。正常启动器显示本机连接信息/公钥指纹，仅现场核对，不将地址/指纹入Git。

进程元数据确认恰好一个进程路径匹配已核对的build/gui-acceptance/LanTrans-0.3.4.exe，窗口标题LanTrans Ver. 0.3.4、Responding=true、HasExited=false；窗口清单也返回同路径及标题，没有读取会话正文/用户历史。进一步置前台的界面操作被工具拒绝，未重试或改用其他界面入口，不声称已接管或直接看到会话。Windows固定材料及正常启动已确认；Mac同源码就绪、完整指纹核对仍待反馈，JSON未发送/未接收，不标12E通过或执行12F。此前退出1是历史条件下的事实，保留而不改写；Agent没有修改系统策略。详细阶段记录见12E回执，文档正常推送skip ci。

### 12E现场失败后：用户授权日志分析，确认原生栈保护失败及容量缺陷

用户反馈两端联系人正常，Mac发送原来触发问题的JSON，Windows点击接收、选目录并确认后退出。该文件不是固定gui-900.json，准确名称/内容/大小/hash未读取；用户反馈与Agent直接证据分开，Mac实际构建/指纹比对及接收目标仍未知。固定合成单例未完成，不进入12F，不重发。

用户明确要求先获取日志、在本机分析后再提交，新增范围为该应用对应时段的必要错误摘要及相关二进制/源码。EventLogReader精确过滤Application、LanTrans EXE、最近两小时、1000/1001，只匹配14:31:30/34两条：LanTrans.Engine.dll，c0000409，BEX64，细分参数2，故障RVA0x1c63d1。实际DLL此处反汇编为mov ecx,2 / int29h，SDK FAST_FAIL_STACK_COOKIE_CHECK_FAILURE=2，确认原生栈cookie失败。故障模块SHA256=070628b224497ea237554ad3044af6728a59fbe128a1c6295f8a876b854a9b58，离线解压固定EXE内嵌引擎得到相同hash；当前本地开发DLL/PDB的hash及CodeView身份不同，未拿错符号栈冒充现场。

进一步确认源码容量缺陷：recvdlg.cpp:1381–1382的midbuf/tcpbuf各MAX_BUF=1024，却交给MakeEncryptMsg/MakeMsg；合法RSA2048/SHA256/hex光密钥与签名已占1024字符，最小封装1068，普通自建请求示例1228。当前tests/ipdict_file_pair.py固定base64能力且断言base64，没有覆盖此分支。CheckVerify已有公钥能力保留及Mac普通聊天/文件不同能力宣告路径也需补回归，但未读取用户信任/身份存储，尚不能断言现场协商hex或具体缓存状态。因此本次故障类别和一处确定源码缺陷已确认，具体现场写坏点仍为高优先候选，未修复、未声明唯一根因。

完整脱敏分析见 [Windows退出专项分析](reviews/task-012e-windows-crash-analysis.md)，阶段回执已更新。Get-WinEvent模块首次加载失败不是“无事件”；改用Windows事件API同一精确查询后成功。静态dumpbin/SDK/Python资源与长度分析均成功，不加载或执行引擎；未读原始转储、用户JSON/正文/私钥、其他应用日志，未抓包/重启/重发或改代码/策略/版本。下一步可直接单点修正Windows请求输出容量，并补生产接收逻辑的合法hex/base64、空/900字节合成文件及已缓存能力回归，再做修复后实机验证；不靠扩大C# catch或强制base64掩盖容量问题。此次只提交已完成的分析及证据，skip ci。


## 12E失败后的职责明确（2026-11-29，America/Los_Angeles）

已同步204a128专项分析并核对StartRecvFile的两个MAX_BUF输出及编码器调用，确认Windows容量合同缺陷归属Windows开发Agent，不是Windows操作系统。另核对MacFiles::parseLegacyRequest，当前确实仅接受0x41900004并只做Base64解码，合法Hex分支未实现。Windows消除栈损坏风险不自动补齐Mac的请求兼容性，两端应分别修本端问题。

新增12E1给Windows修容量与隔离回归、12E2由本Mac端负责编码兼容与回归；当前只是任务/责任落地，未修改生产代码或声明修复完成。两者完成后正常合流到同一提交，各自构建并核对产物，再安排一次定向复测/必要现场定位，随后12F。独立专项分析的现场唯一破坏点尚未锁定，继续保留证据边界。

本次仅静态核对和文档分派，未发送文件、运行引擎或新增现场诊断，不改策略/版本。检查文档链接与git diff --check，正常文档提交使用skip ci。

## Windows 12E1完成：有界接收请求与双编码容量回归（2026-11-30，Asia/Shanghai）

已接收8abc978分工；Windows实现`466366cd483509127e5893b21996d5704f51a60c`已推main。StartRecvFile改用MakeRecvPacket生产构造入口，封装及完整v1请求在MAX_UDPBUF=32768有界DynBuf中生成，发送缓冲同容量；分配/加密/容量失败长度归零、不发布部分帧，沿正常错误清理返回。保留身份、签名、模式、文件体加密和保存要求，不强制base64或关闭栈保护。请求正文与最大头部的保守完整上界2788字节；原1024字节不足以容纳合法签名hex请求。Mac生产代码/版本未改，12E2仍由Mac端负责。

新增生产MakeRecvPacket回归复用ExportCrypto测试构建，公开合成密钥/内存Cfg和Host，不发送数据、不读用户文件或信任存储。六组base64/hex/已缓存hex能力×空/900字节元数据，真实解析/解密/验签及正文核对；旧容量用新方法安全拒绝来证明不足，保护字节、精确/少一字节边界、最大正文/头、不支持能力与超长失败均断言。本机只静态核对及git diff --check退出0，未运行受限脚本、构建或现场客户端。

最初API请求403限流（remaining=0）与浏览器工具停止导致结果尚未核实，**提交/推送本身一直成功**。额度恢复后API独立核对[原CI 46370953108](https://github.com/Tinkerzyx/Lan_Trans/actions/runs/46370953108)精确head=466366cd483509127e5893b21996d5704f51a60c、completed/success、Windows/macOS两job及全部步骤success。新增Verify bounded production receive requests with base64 and hex步骤success，脚本调用测试程序并检查非零退出，故生产构造/安全容量合同回归通过；未下载逐行日志，不虚构各组wire_bytes输出。原12B/12C、Windows完整基线及Mac既有app/包检查分别success，不当作Mac12E2已实现或现场故障已恢复。

本次Windows GUI artifact15354482718、Mac普通artifact15354382231、Windows普通artifact15354168741均API核对上传且未过期，同head，7天保留。完整链接/期限/实现边界见 [12E1回执](reviews/task-012e1-windows-request-capacity.md)。Mac包尚无12E2，不要求用户拿它做最终复测；远端main核对当前仍为466366c，待对方12E2正常合流后生成新同源码两端包，再另行安排定向复测。原现场唯一破坏点仍未锁定、用户故障未标修复，不重发旧文件或执行12F。本轮最后仅提交回执/交接，skip ci；API证据留build/task12e1-ci-*.json，旧stash未恢复。


## macOS IPMessenger 源码路线评估（2026-11-29，America/Los_Angeles）

用户本轮要求分析 Downloads/IPMessenger0E3src.tar，提出改写及 GitHub 推进方案；未要求实施替换或发布。当前 HEAD=1f92abb，工作区已有 tests/files/FileIntegration.swift、FilePeerTests.py、ImagePeerTests.py 修改，本轮保留。VERSION.txt=0.3.4，未升版。

实际执行：读取 docs/development.md、docs/handoff.md、AGENTS.md 和 wire-protocol.md；git status --short、git remote -v、git rev-parse --short HEAD；tar -tf/-tvf 清点归档；Python tarfile 检查成员路径与链接后仅解压到临时目录；rg/sed/wc 静态检查 MessageCenter、CryptoManager、工程和 Info.plist；xcode-select -p 返回 /Library/Developer/CommandLineTools。最初 Python 不支持 extractall(filter=...)，后续手动校验路径时修正 /var 与 /private/var 的解析差异，最终解压成功。归档 SHA256=b000308bd29b6ff9f30bd86dbc26ccd8e7ce33e4dec4d6bb367be8e620c4c070。未编译或运行归档代码、安装依赖、启动网络测试、修改产品代码或提交推送。

结论：包内 MARKETING_VERSION=0.14.3、部署目标11.5，Objective-C/AppKit/XIB，MessageCenter.m 3651行，网络/用户/界面耦合；有RSA/AES/SHA256、Base64/Hex消息处理、递归目录与剪贴板附件实现。IPDict能力常量存在，但未找到IP2字典编解码路径；TCP附件请求构造与处理为传统明文路径，不能代替现有LanTrans加密附件合同。默认用户名/指纹身份不同于LT3设备token。Sparkle通过SPM引用，Info.plist保留原作者更新源和公钥；正式集成必须改为LanTrans发布配置。CLT存在不等于原Xcode工程构建通过。

官网 https://ipmsg.ishwt.net/en/about/ 明示BSD-3-Clause，下载页 https://ipmsg.ishwt.net/en/download/ 列出0.14.3、Apple Silicon/Intel和Xcode26.6源码。网页说明是上游依据，尚未逐字节证明本地tar与官方发布包一致。引入时保留版权、完整许可和第三方声明。

建议：同仓库短分支开展有界技术验证，保留Windows及现有Mac基线；先追溯来源、独立构建，再验证原Mac/IPMsg与原Windows、原Mac/IPMsg与LanTrans Windows、现LanTrans Mac与LanTrans Windows三个组合。依据身份、加密消息、加密附件、目录/图片和取消恢复结果，决定整体引擎适配或模块抽取。优先考虑目录/系统集成复用；沿用现有SwiftUI及共享协议资产。GitHub建议一个总Issue、来源/构建/兼容矩阵/架构决策/目录集成/验收六个小任务与对应PR；本轮仅提出安排，未创建远程Issue或PR。下一步是源码来源归档和独立构建验证，不直接替换生产路径。现有12E1/12E2及现场验收状态不因本分析改变。


## 任务13编号与逐步交接安排（2026-11-30，America/Los_Angeles）

用户确认直接复用可用模块、减少重复实现，并要求总任务/子任务编号与逐步交接。本轮新增任务13总计划及13A任务卡，roadmap已链接；阶段13A来源基线→13B独立构建→13C兼容验证→13D组合决策→13E集成→13F验收分发。当前只派发13A，未执行源码导入、构建、网络测试或GitHub写入。直接复用优先，必要时薄适配；不自行设计密码学、不削弱现有保护或规避工具限制。

实际命令：pwd、git status --short、读取现有任务/roadmap/handoff/development与write-page技能；首次用python写更新因默认解释器编码报错，改用python3成功。写入上述任务文档后执行git diff --check和相对链接核对。保留原有三个tests/files修改及上轮handoff分析，不改产品代码/版本，不提交推送。下一接手方为Mac开发端，执行docs/tasks/task-013a-source-baseline.md并提交编号回执；任务12未完成项原样保留。


## 13A执行与GitHub交接（2026-11-30，America/Los_Angeles）

用户授权上传任务并继续执行。任务计划d89c3a2已成功推送main；GitHub总任务#1、13A交接任务按编号建立，本仓库Issue/PR作为交接收件箱，不新建外部邮箱。Mac在codex/task-013a-source选择性提交源码和文档，原有三个测试文件未提交修改原样保留；未声明其归属或覆盖它们。13A原始导入92文件，逐文件清单、完整BSD许可、复用清单与回执已准备。Python普通HTTPS下载官方gzip包，与用户tar解包内容的路径集合/全部SHA256一致；两个封装各自哈希见来源文档。

实际执行git add/commit/push文档、git switch -c、tarfile安全路径核对及字节导入、urllib官方下载/内容比较；完成后核验导入树、git diff --check。未构建或运行应用，不改版本/产品入口/Windows源码。第三方Sparkle具体版本许可及Acknowledgement条款留13B核对，不算分发已就绪。13A交Windows做静态PR审阅，不需Windows重建/发送文件；下一Mac任务13B独立构建，先检查工具链。


13A发布确认：实现提交6273552已推送codex/task-013a-source，PR https://github.com/Tinkerzyx/Lan_Trans/pull/3；总Issue #1、交接Issue #2均已创建。Windows端静态审阅范围见PR，不派发构建或网络现场任务。使用仓库名与LanTrans/13A标识隔离交接，无外部邮箱或跨仓库消息。

顺带进行13B工具链预检：xcode-select -p返回/Library/Developer/CommandLineTools；xcrun --find xcodebuild失败（unable to find utility），/Applications/Xcode*.app无匹配，SDK版本27.2。尚无可用完整Xcode证据，未尝试构建、安装、切换路径或启动应用。13B下一步需先具备完整Xcode，再按原工程解析依赖并构建；本预检不标13B完成。


## 13B Xcode已就绪，依赖下载受阻（2026-11-30，America/Los_Angeles）

用户反馈已安装打开，实测完整Xcode27.2/27B52、首次初始化检查退出0、arm64、SDK27.2，系统选择路径为/Applications/Xcode.app/Contents/Developer。新分支codex/task-013b-build，以a589cff为基线。执行原项目xcodebuild -list，停在Sparkle解析/获取，未进入编译；build/task13b/project-list.log保留。同期git ls-remote未返回，curl正常GitHub HTTPS检查15秒退出28，未据此断言原因。停止本轮等待进程，无网络设置/上游代码/产品版本变更。

新增13B任务卡和阶段回执，下一步GitHub连通后继续依赖解析与独立arm64构建；Xcode不用重复安装。Windows继续13A静态审阅，本轮无新Windows运行任务。原三个测试修改未合入。远程同步状态以实际push结果为准。

13B本地记录提交67f0ff4；本次push亦持续未返回，已停止该次推送，未确认远程分支创建或发布成功。下一轮先核对远程实际状态再补传，不将本地提交当作上传成功。清理本轮工程列举命令遗留的下载子进程；原始源码92文件哈希再次核对一致。
## 接收Windows 13A反馈并修正文档（2026-11-30，America/Los_Angeles）

通过gh issue view 2 --comments及gh pr view 3取得实际反馈。Windows已审阅a589cff并接收来源/92文件原样快照/许可记录/复用清单，PR仍OPEN；合流前要求更新发布状态和diff检查范围。已同步总任务、13A任务/回执与图片复用边界；上游剪贴板图片仅确认接收显示，双向语义留13C。

Mac复核：git diff --check d89c3a2...HEAD -- docs退出0；上游差异检查及全量退出2，仅.gitignore:54、AppControl.m:140、Config.m:536/600四处既有空白诊断。此前“git diff --check通过”的笼统记录仅适用于当时文档范围，在此明确更正；保留上游字节不改。Windows同样记录docs=0、全量=2。

本轮GitHub读取成功，但git fetch普通入口超时（低速15秒）；不把API可读等同Git传输恢复。Mac另分支已有13B预检：Xcode27.2就绪，Sparkle下载受阻，13B未通过。Windows当前无需新增构建/发送任务；后续接手是13B依赖/独立构建。原有测试修改保留。


## 13B本机构建与窗口观察完成（2026-11-30，America/Los_Angeles）

已将13A修正8cf4bbc合入codex/task-013b-build，handoff追加段冲突保留两侧记录解决；现有三个测试文件未纳入。SparkleGit获取完成，锁2.10.1/ab7d712；原生框架下载无进展后从manifest官方URL正常取得zip，SHA256匹配4c2e48a3…，按SwiftPM实现放入正常缓存后成功。上游快照/依赖manifest不改，构建只在build副本。

Xcode27.2不支持原11.5部署目标，首轮失败，命令行覆写实验目标12.0后Debug/arm64构建退出0；新增tools/build-ipmessenger-baseline.sh和锁文件/许可/说明，再次运行亦退出0。产物及zip位置、hash、警告、实际命令和界限详见13B回执。原92文件及路径集合再次核验一致，VERSION.txt仍0.3.4；文档/脚本diff及bash语法通过。

lsof确认LanTrans占2425，选择空闲34259启动原版；确认原版进程/UDP/TCP监听、LanTrans原端口保持。CUA两次窗口检查超时；用户先确认只有图标，随后按源码确定的⌘N入口明确确认新消息窗口出现。基础启动观察成立，证据为进程/监听和用户反馈，不冒称Agent直接看见。原版可产生自身配置/密钥及独立端口上线广播；无消息/文件发送、无双端互通验收，未停原客户端。

13B本机执行完成待静态接收，GitHub任务#4；交Windows只审阅入口、锁/许可及证据范围，下一步13C离线兼容对照后再派实机任务。PR#3仍未合并，本项以13A分支为base独立PR；最终链接及提交以发布结果为准。


13B发布确认：实现4a7789f已推送，PR https://github.com/Tinkerzyx/Lan_Trans/pull/5，base为codex/task-013a-source；GitHub交接Issue#4。新增LICENSE文本副本只去除行尾空白，原依赖及上游文件未变。最终增量文档/脚本git diff --check退出0；未提交的原三个测试文件仍保留。Windows按PR做静态接收，下一Mac阶段13C离线对照。


## 13B静态接收与13C1离线对照（2026-11-30，America/Los_Angeles）

已通过gh读取Issue#4及PR#5审阅，Windows接收c98e78b的13B增量，无阻塞项；未合并或关闭任务。补充Sparkle2.10.1自身要求macOS12已纳入构建说明。新分支codex/task-013c-compat，以13B为基础。

13C1直接链接13B原始对象（排除main.o）和自有离线测试main，调用原NSData/NSString及MessageCenter附件解析，不创建NSApplication或调用startupServer/密钥/文件流接口。tools/check-ipmessenger-offline.sh先刷新原对象；Python从既有公开Windows参考生成独立Base64/预期字段，数据留build/task13c。实际执行两次，第二次含刷新构建，均退出0：60向量四方向Hex/Base64一致，6组legacy附件ID/中文emoji/64位大小/类型/数量匹配；image.legacy为普通文件、clipboard=0。

静态矩阵覆盖发现/身份/聊天/请求/目录/图片及12E2已知缺口。纠正潜在误解：Windows Peer对非LT3有fallback，原版不一定无法出现联系人；图片语义与现代加密附件不能据元数据通过而算兼容。13C整体未完成，尚未实体测试或正式选型；交Windows静态核对后另派13C2。回执和任务卡已新增，原三个测试修改未合入，不改产品版本或上游。bash语法、增量diff、原92文件核验通过；无新网络测试。


## 13C2A操作卡与统一交接格式（2026-11-30，America/Los_Angeles）

用户明确要求完整交接：任务/对象/状态、PR链接、40位SHA、范围、是否运行/发送、Issue与PR双处反馈、下一方/下一步。已写入任务13通用约定，新增13C2任务卡和全未执行的阶段记录。13C1审阅851d8d9已接收无阻塞，当前只交Windows审阅端13C2A；接收后Mac协调端分别派两端13C2B准备，均就绪后13C2C仅发现和两条合成中文文字。

材料固定源851d8d98e5d4c2649497800d0f515796bd27570b；Win LanTrans0.3.4与原Mac IPMessenger0.14.3，同端口2425。原Mac34259不算就绪，旧Mac LanTrans由用户正常退出；不强退、不覆盖身份。静态检查Windows旧启动卡发现任务12 JSON提示，本新任务预先用已核验EXE正常打开，不运行旧卡或在策略拒绝后换入口。附件和图片不测，身份/加密不可直接核验单列。

实际命令：git status/log/branch，读development/handoff及任务/启动器源码，创建codex/task-013c2-plan并编辑文档，检查链接和增量diff。未构建/启动/端口探测/现场发送，不改版本/上游/产品，三个既有测试修改保留。后续发布完整SHA和PR由Issue/PR正文载明。

## 13C2A接收及13C2B派发（2026-11-30，America/Los_Angeles）

实际gh读取Issue#8/PR#9：Windows接收46bd6934f4f28710a3d576e2ad3804fbbbd8574a，无阻塞；提示已正确启动的唯一实例应复用。用户确认旧Mac两应用已退出、两端同网可配合。创建codex/task-013c2-prepare，git archive固定851d8d9的Mac原版/脚本/锁/清单至build/task13c2/baseline；重建退出0，92原文件哈希一致，app0.14.3/arm64，主程序hash/大小见Mac回执。

pgrep/lsof先确认旧进程与2425/34259监听无匹配，再按已审参数正常启动新app2425。实际唯一IPMessenger进程及UDP/TCP2425成立，无LanTrans进程；不改策略/防火墙/身份，不强退，不读私有内容。正常启动可有自身上线广播；未发送文字/文件或派现场13C2C，新窗口尚未直接观察。

新增13C2B Windows执行卡与Mac准备回执。Windows接手是执行准备，不再重复静态审阅A。允许固定源核验、必要正常构建、直接EXE启动及唯一2425检查，不发消息/附件。反馈Issue与对应PR，完整head及固定受测SHA分开，Mac接收双方回执后派13C2C。原三个测试修改未纳入，不改产品或版本。首次批量状态编辑遇脚本文本编码错误后改用补丁完成；最终文档链接/diff检查通过。

## 13C2C单向发现与身份显示限制（2026-11-30，America/Los_Angeles）

已读Windows最新13C2B回执ed54b165bc3a512aec5c6d97cd457aa36cb1f896：同固定源重建、版本/内嵌引擎/hash及唯一2425就绪，旧策略失败是历史，用户自行更新后解除。接收评论已同步Issue#10/PR#11。用户随后按卡发现时报告Mac可见Windows、Windows不见Mac，依卡停止，未报告文字/附件发送。

Mac本轮pgrep/lsof复核仍唯一原IPMessenger占UDP/TCP2425。静态检查固定851d8d9发现app/Program.cs:49/241/247的device-格式联系人/消息过滤，原生Peer的非LT3 fallback不满足；先前13C1只看底层遗漏此界面门槛，已在矩阵更正。确定GUI兼容阻断与现场现象相符，但没有包/实时快照，不声明包已到达或唯一网络根因。

新分支codex/task-013c2-discovery-gap，交Windows13C2C-F1只静态确认身份展示链路及最小适配建议，不要求改代码/放宽过滤/伪造身份/关闭保护。不构建/启动/发探针/抓包/读取私密内容。接收后Mac汇总13C3并交13D选型，不让用户重复失败测试。原测试修改保留，版本/产品未改。

## F1接收、13C3综合与13D决策派发（2026-11-30，America/Los_Angeles）

已通过gh读取Issue#12/PR#13正式审阅：Windows接收9d828e8ce9d8caeaa31389a34c36b7f8f14e3720，无阻塞项，确认完整身份显示链路；没有包/运行时快照证据，不扩大现场原因结论。新分支codex/task-013c3-summary，新增13C3综合与13D决策卡。

13C3推荐组合A：保留MacIdentity/ChatStore/MacSession/共享协议及附件授权，原Mac优先复用附件解析、目录遍历/流头流程和原生交互；现有SwiftUI入口先保留，不强制改语言或整UI重写。原版整体接管和Windows新增旧IPMsg展示不作为默认。目录需接现有加密流/路径/取消合同，不能直接生产使用明文socket；12E2仍采用路径必须收口。

已明确评估完成不等于全部互通通过，不要求重复原版现场测试才能13D。交Windows审阅端静态决定A或具体需改项；接收后Mac执行13E1。实际本轮只读任务/反馈/现有头文件并写docs，检查链接和diff，不构建/启动/端口检查/抓包/发送，不改产品/版本/上游，三个既有测试修改保留。完整head/PR/Issue发布在交接正文。

## 用户修正最终架构与13D更新（2026-11-30，America/Los_Angeles）

用户明确终极任务为原Mac IPMessenger内核基础加LanTrans原有界面，不交付原版UI来适配Windows。此前13C3推荐现MacSession为主体仅借模块偏离目标，已承认并重写13C3/13D。原版UI只用于先前实验；目标原MessageCenter发现/收发/附件生命周期经必要UI解耦/身份与协议适配接LanTrans界面，现有身份/信任/协议资产复用，不能变成两引擎/两密钥库并行。

本次在原PR#15/Issue#14上更新，不新开一轮选产品路线。旧head f03e47a9a55d4fb9ca338d19e85a4ca11a25f9d1相反建议不再有效；Windows改审用户确定方向的最小实施边界，接收后Mac13E1交付原内核独立目标/离线事件桥接代码，后续在LanTrans界面完成发现/聊天/文件目录图片。未构建/启动/发送，无产品改动，版本/上游/三个既有测试修改保留。

## 13D新路线接收与13E1代码实施（2026-11-30，America/Los_Angeles）

最初gh只返回旧f03e47a审阅，未误记新路线接收；按用户授权先做离线独立目标，随后读到Windows正式接收0a5b15d28f49651f469330d670f8c5ec424c5ec4，无阻塞。新分支codex/task-013e1-core，真实代码见platform/macos/ipmsg-core及工具/测试。

派生目标直接编译原MessageCenter等18源，5文件最小补丁剥离AppControl/PortChange/Notice/NSAlert/NSApp与Sparkle，源92文件先逐字节验证、只在build副本打补丁。真实网络流程保留，公开离线C门面在Config/密钥/socket前明确NOT_READY，不并启旧MacSession或替换生产入口。Config/单例/密钥提供器及真实异步回调归属仍需13E2接线。

本机构建/链接+C11/Swift最终全退出0，覆盖原6组Windows元数据到Swift、64位/UTF8、容量/坏输入无部分事件、128队列、Stop/代次/旧代次/销毁与独立句柄；nm无原UI/更新依赖。首次链接遗漏NoticeControl及临时生成脚本错误已修正，原弃用警告保留。bash语法、增量diff和92源验证通过；新检查已接Mac CI，远端结果不预填。无构建Windows/联网/启动客户端/读密钥/发送或用户操作，原三个测试修改未纳入，不升版。

交Windows13E1代码审阅/CI；接收后Mac13E2先接原内核的真实身份/单一配置密钥/单例线程归属，再在LanTrans界面做发现/文字。12E2仍采用路径需回归，替换要等价映射。完整head/PR/Issue发布在交接正文。

13E1发布/CI确认：PR https://github.com/Tinkerzyx/Lan_Trans/pull/17，Issue#16；实现f455f96c9e98a650f2912429cc84dd6c1b99c9ab。gh run view独立核对CI46401087364精确head、completed/success，Windows/Mac两job及全部步骤成功，新增原内核C11/Swift离线步骤success。未下载逐行CI日志，不虚构远端具体输出；原生产Mac app artifact不是换内核产品。本补记录只文档，代码不变，skip ci；审阅head与实现/CI SHA在交接正文分别列明。

## 13E1接收及13E2A身份存储和串行事件（2026-11-30，America/Los_Angeles）

已gh读取Issue#16/PR#17，Windows按b9f55b61247888e57cc2df985873800484869c67明确接收13E1离线范围，无阻塞；要求先提供器/线程/事件数据接线。新分支codex/task-013e2a-providers，实际接CoreProviders到现MacIdentity/ChatStore生产路径，Prepare原MessageCenter绑定token，进程内单准备owner，失败/Stop/Free释放；没有调用生产Prepare读用户存储。

C API及CoreHost回调统一串行队列，旧32字节ABI保持，新64字节V2含code/text/peer/status和代次序号，Stop/Free拒旧回调；完整文本不再丢失，未核验消息不能经旧布局读成认证消息。隔离test库固定身份与路径入口不进入生产，nm检查无测试符号。Start仍NOT_READY；原Config/UserManager/CryptoManager和原线程/定时器待13E2B，未简单打开旧引擎。

实际检查入口最终退出0，旧C11/Swift参考及新增真实Store临时密钥复用/单owner/原身份绑定/并发事件/延迟回调完成后隔离/资源上限通过；提供器程序再运行3次均0。Mac bash空数组与测试/var链接路径初始化失败已修正，生产Store规则未改。语法/diff和92源验证通过，CI接同入口待实际核对。无联网/客户端重启/消息文件发送/系统设置改动，三个原测试修改保留，版本不变。交Windows13E2A代码审阅，接收后Mac13E2B接原配置/密码学/单例线程及发现文字；完整head/PR/Issue在发布正文。

## 13E2A Windows P2测试竞态修正（2026-11-30，America/Los_Angeles）

定时检查读Issue#18/PR#19，Windows对263a7a提出并发末事件Pop可返回EMPTY而测试未接受。已修正测试正常处理EMPTY，保留只有成功消费计数及64条完整唯一集合；新增确定性单事件双Read/双Pop，依次OK/EMPTY，生产合同不变。完整check-ipmsg-core.sh退出0，日志check-e2-review-fix.log。旧实现CI46419041577精确SHA双端success已核实，不代替新修正CI。真实任务捕获代次与pending投递有界准入留13E2B，当前不联网/不改产品，三个原测试修改保留。

## 13E2A P2源码接收及13E2B实施编排（2026-11-30，America/Los_Angeles）

已读取Windows最新Issue#18/PR#19：P2在c8bd3d6612f8b3299ec9453e8007986f64f0129c源码复审通过，无新增修改项；最终接收仅待CI46421603697精确该SHA成功。当前独立查询仍in_progress，不预填通过。

新增13E2B Mac实施卡，分B1任务开始时代次和pending投递有界准入、B2原配置/单例线程归属、B3同一ChatStore密码学信任/协议、B4 LanTrans界面实际接线及有界联网验证。不是另派Windows重审计划；Mac下一步B1交代码，Windows之后审实际增量。用户不重启/发送；原内核网络/配置尚未接好不开放ready。

本轮只文档编排及GitHub核对，diff/相对链接检查，未构建/联网/读私密存储，不改生产或原三个测试修改。任务13E2整体仍未完成，完整head和发布位置由对应Issue正文记录。

## 13E2B1订阅代次与pending准入代码（2026-11-30，America/Los_Angeles）

13E2A P2源码及精确CI46421603697/c8bd3d6双端success已核对；按其条件接收已在Issue#18/PR#19回报。用户要求Mac继续实施，分支codex/task-013e2b1-admission。

真实MessageCenter host换创建时代次固定的LTIPSubscription，pending在复制/dispatch之前按128条/单条64KiB/1MiB锁定预留；事件数组128/4MiB独立上限。超限关准入、单终止block，Stop/Free关准入，finally和复制异常归还预算，不递归重试。原网络/定时器仍未启用，不冒称已全部接线。

完整check-ipmsg-core.sh退出0，新增暂停实际串行队列灌256条的数量/字节准入确定性用例，实际预留128/17条、恢复后0预算；停止后0准入、真实订阅延迟完成隔离通过，原C11/Swift/提供器回归继续通过。无用户存储/联网/客户端操作，原三个测试修改保留。交Windows审B1实现和新精确CI，接收后MacB2配置/单例线程，再B3密码学/B4界面。回执task-013e2b1-callback-admission.md，完整SHA及PR由发布正文列出。

## 13E2B2配置/对象归属实现（2026-11-30，America/Los_Angeles）

用户要求继续，基于已接收B1/705cf8e5cbd367410127337b452688765785aeb8新分支codex/task-013e2b2-context。真实MessageCenter共享Config/Users读取改实例注入，Facade每会话纯内存Config/原UserManager，旧NSUserDefaults初始化和save禁用，全局中心/用户/包号入口拒绝，发送/请求包号改实例；通知用固定订阅，Stop断通知和上下文，释放对象。

实际check-ipmsg-core.sh最终退出0，原发现编码器输出两个隔离显示名、原UserManager添加/通知、联系人1/0隔离、四旧入口拒绝和Stop互不污染验证通过，原C11/Swift/Store/B1回归仍通过。nullable属性编译错误已修正。没有联网/用户存储/客户端操作，三个原测试修改保留，不升版。原thread/timer/延迟应答/取消尚未完成，Start仍关，不把本配置子范围写成B2/13E2整体完成；下一Mac代码段继续原任务生命周期，再密码学/界面。交Windows只审实际代码范围与新CI，完整发布SHA/链接见Issue/PR。

## 13E2B2配置CI接收条件满足及R1延迟任务实现（2026-11-30，America/Los_Angeles）

实际gh读取Issue#24/PR#25及run46428660565：Windows配置源码静态通过无修改项；首次Mac runner未获分配被取消，Windows原生重试，attempt2精确530ac94762168ed7a10d5f4700a28de4ec12690c completed/success，两job success，满足其CI条件。未虚称首次Mac测试执行失败或下载逐行日志。

用户要求继续，在codex/task-013e2b2-delayed-runtime实现原broadcastEntry补发及延迟ANSENTRY的实例调度：64待执行/执行中预留、注册/Stop竞争关闭、系统timer取消、执行屏障、创建时宿主票据、异常归还预算。Facade在清Config/Users/Store前关闭并等待。原92文件原样，build派生补丁维持原发送块/延迟值。

实际bash tools/check-ipmsg-core.sh退出0，新增正式archive离线RuntimeTests截获原broadcastEntry发送入口，验证真实延迟登记、64/65、取消/幂等、实际执行、执行中Stop等待、异常清理、取消释放捕获对象、20轮32并发登记/停止；旧C11/Swift/Store/B1/B2回归保持。首次新增模块-Werror符号比较错误及文档脚本编码错误已修正。未调用生产Prepare/用户Store或启动客户端/联网发送，版本不变，三个原tests/files修改保持且不提交。

本子段交Windows代码审阅端，完整SHA/新PR/Issue见发布正文。B2仍剩原监听/连接/下载/消息后台线程及retry/trash NSTimer；后续Mac继续，B3密码学/B4统一界面/附件目录图片和13F实体验收未完成。用户当前无需操作。

## 13E2B2-R1接收及R2监听/收信任务实现（2026-11-30，America/Los_Angeles）

Windows在Issue#26/PR#27正式接收完整3e26998a2e8e52e32665ba5d0656a596797bb770，无阻塞项；Mac独立核对CI46435403183 completed/success、双job success，已双处回执/更新Issue#1。用户要求继续，创建codex/task-013e2b2-workers。

新增16个queued/running worker准入与共同关闭/等待，实际原UDP/TCP监听和收信方法换实例登记；原select轮询runtime停止、finally释放原锁，shutdown等所有已登记任务结束才close fd，修原tryLock遗漏尚未入锁任务。真正启动部分失败清理、单次尝试，ready门槛仍关；Facade调用实际shutdown后才释放Config/Users/Store。原连接/下载worker显式拒绝、接受fd拒派发即关闭、自动剪贴板下载禁用且报告，未宣告未接附件能力。

实际bash tools/check-ipmsg-core.sh退出0，新增WorkerTests链接正式archive，16/17准入/执行屏障、AF_UNIX两原空闲select循环及fd关闭、测试子类局部启动失败清理、原收信宿主投递、附件worker拒绝、40轮24并发登记/停止、自身Stop异常回收通过；旧C11/Swift/Store/B1/B2/R1保持。未执行真实IP绑定或收发数据、生产Prepare/用户Store/客户端。bash语法和diff检查通过，构建92源校验通过。

R2本子范围交Windows代码审阅与新CI，完整SHA/新Issue/PR见发布正文；并非全B2完成，原retry/trash NSTimer待下一段，连接/下载待实际授权和socket取消适配；B3/B4、文件目录图片/12E2路径回归与13F待。版本不变、三个既有tests/files修改保留不提交。当前无需用户或Windows客户端操作。

## 13E2B2-R3定时器接线（2026-11-30，America/Los_Angeles）

本轮心跳用户新增“核对后继续下一步，不停住”授权。起始R2尚无审阅、CI queued，不伪造接收，在其后建codex/task-013e2b2-timers实施；随后收到Windows对完整d01638eb6845b7c4c6f559ae63a36f03cf44feb2静态通过无阻塞，Mac再查CI46439783889 completed/success、双job success，接收条件满足。

R3复用R1 dispatch source，增加LTIPTimer周期/单次/失效句柄，与延迟任务共享64槽，保留原0.75秒三次重试及24h过期。RetryInfo/SendAttachment派生类型改句柄；原ACK解析直接取消，替换键隔离旧timer，ACK早于发布不重插；失败清本记录并报告。取消不在原集合锁内等待，Stop仍等执行完再清retry/attach记录。未适配附件发送在文件读取前拒绝，连接/下载门槛和Start未开放。

实际bash tools/check-ipmsg-core.sh退出0，正式archive TimerTests覆盖无RunLoop周期/自取消、64/65共享上限、Stop执行屏障、原sendMessage/retry三次耗尽、原合成RECVMSG解析与下一周期无重试、旧键替换、ACK早于发布、容量拒绝清记录、过期/外持附件移除取消。旧C11/Swift/Store/B1/B2/R1/R2回归保持；构建验证92源及生产符号，语法/diff通过。没有IP socket、客户端、数据发送或生产Store访问。此前rg一个未存在头路径返回2后改为实际源码路径读取，不改产品依赖。

新完整SHA/Issue/PR由发布正文固定；Windows只审实际增量/新CI，不要求用户操作。Mac下一实施B3离线密码学/信任提供器，R3阻塞项优先回修，不因待审停止独立实现，也不把未审/CI写成通过。B2真实并发/可中断I/O及B3/B4、附件/12E2/13F仍未整体完成；版本及三个既有tests/files修改保持。

## R3 Windows P2优先修正（2026-11-30，America/Los_Angeles）

继续B3期间读到Issue#30 Windows反馈：042d5a0耗尽回调可能删除同key并发替换的新RetryInfo，暂不接收。按用户优先回修要求，将未提交B3文件定向stash（只CoreProviders、派生补丁、B3测试和检查脚本；三个原tests/files修改不stash），切回原R3分支独立修复。

耗尽报告后同sendList锁内比较对象身份再remove，记录已替换则返回，不清新记录。实际TimerTests宿主暂停已进入耗尽的旧tick，再另一线程实际sendMessage替换同key，确认替换完成后放行旧tick；新记录存活、timer能实际重发、合成原ACK取消成功。完整check-ipmsg-core.sh退出0，日志check-r3-review-fix.log；diff通过，无网络/生产Store。修正单独上传原PR#31/Issue#30完整新SHA及新CI，B3不混入，R3仍未接收。随后恢复B3独立工作，不因复审停止。

## 13E2B3A内部离线密码学提供器（2026-11-30，America/Los_Angeles）

R3 P2修正4e55f8f独立提交/上传原PR#31后，B3未提交改动从定向stash恢复，分支codex/task-013e2b3-crypto-provider先快进新R3再pop，补丁自动合并无冲突；三个原tests/files始终未stash/提交。R3修正CI46444954661当前in_progress，不预填已接收。

同LT_ICProviders/既有Store新增内部CheckPeer/ConfirmPeer/Transform。明确指纹确认、canonical LT3/DER、每次检查pin、未知/变化/自钥拒绝；直接复用已有LT_CSign/Verify/Seal/Open和MacCrypto，不导出Store私钥，不新增生产身份/Store。派生旧CryptoManager共享入口抛拒绝、直接startup返回NO。公开C门面/原网络尚未接新原语，Start不开放，不把低层验签当语义身份/端点/重放已认证。

实际check-ipmsg-core.sh退出0，新增测试真实临时Store/临时对端密钥：未知不写pin/指纹确认/重开密钥pin复用/变钥自钥拒绝、同Store签验封装打开与已有接口交叉、合法帧SIGN篡改/查询及短输出清理/坏封装、旧启动入口拒绝。全旧C11/Swift/Store/B1/B2/R1/R2/R3含P2确定性回归保持，92源/正式符号/旧UI依赖验证、语法/diff通过。测试ADL data重载编译错误已修正；初读误用.h为.hpp/glob不存在路径后按rg --files定位，未安装依赖。

新完整SHA/Issue/PR由发布正文列出。Windows只审B3A内部提供器增量/新CI，R3原PR另复审；下一MacB3B原MessageCenter身份/协议/信任实际接线及单状态队列，再B4原LanTrans界面。无生产Prepare/用户密钥Store/IP绑定或数据发送，未升版，不标B3/B2/13E2全部完成。当前用户无需操作。

## 13E2B3B1原入口可信会话状态（2026-11-30，America/Los_Angeles）

已读GitHub正式接收：R3修正4e55f8f/CI46444954661和B3A fe8468f5/CI46446101890双端success，Mac独立核对同head。用户要求继续，在codex/task-013e2b3b-session-lane接同Store/peer pin的LT_Chat工厂及独立串行CoreChatLane，不重写语义算法。

实际派生MessageCenter破坏性解析前路由IP2及配置后v1回执，验签后身份/端点/重放/回执沿用现有Chat；已验证Incoming经固定Subscription入V2认证正文，旧回调仍unverified。Facade Prepare创建未配置lane，close先等runtime worker/socket，再stop lane，最后free Store；无lane同步反调coreQueue。SEND只排128包/4MiB有界队列，无真实发送，活动peer不能替换，公共C门面/Start未开放。

实际check-ipmsg-core.sh退出0：新真实隔离Store/peer Chat生成包经原入口，端点/密文/签名正确但UID错均拒，重复不交正文、ACK排队；出包/真实回执往返纯内存，64并发状态、输出上限、在途认证回调暂停时Stop等待/晚包拒绝通过。原C11/Swift/Store/B1/B2/R1/R2/R3含P2/B3A保持，92源/生产符号/旧UI依赖、语法/diff通过。无IP socket、客户端、用户Store或数据发送。三个旧tests/files未提交，版本不变。

完整新SHA/Issue/PR由发布正文固定；交Windows代码审阅端与精确CI。下一MacB3B2发现/公钥交换和用户确认控制入口、有界多peer/端点/生产CSPRNG、取包到原socket及重试tick与真实I/O/状态归属；再B4原UI。不能把单peer/纯内存包接线当B3B/B3/13E2完成，附件/12E2/13F仍待，用户无需操作。

## 13E2B3B2A确认控制与多peer（2026-11-30，America/Los_Angeles）

用户“继续b2b3”按上轮下一步B3B2执行并已告知。读取Issue#34 Windows正式接收B3B1完整1720faf1，独立核CI46451331159同head、Windows/Mac两job success；创建codex/task-013e2b3b2-peer-control。

新增单Store CorePeerDirectory串行控制多lane：32总/8配置、120秒待确认提议，进程内不复用票据绑定key/peer/端点，精确指纹确认，活动换key/改址/端点复用拒绝，已知pin不自动激活。系统CSPRNG生产起始包号无回落，总未发送队列128包/4MiB且目的地/轮询取包。真实Facade新增固定C快照/Offer/Confirm/Counts/SendTo控制与public-key同目录归属；原入口路由协议选peer，Start/真实发送仍关。

实际check-ipmsg-core.sh退出0，新公共C API集成检查覆盖stale ticket/错误指纹、活动冲突、两peer出包目的地、原入口到真实V2认证正文/ACK、32/8/总输出上限与排空恢复、先拒容量再写pin、Stop/重开Store及跨句柄旧票据拒绝；C11 sizeof/offset和全部旧基线保持。首次block捕获autoreleasing输出参数-Werror已改强持结果/返回后写输出。原92源/生产符号/旧UI依赖、语法/diff通过。无IP socket/客户端/生产Store或数据发送，版本及三个原tests/files修改保持未提交。

完整新SHA/Issue/PR由发布正文固定，交Windows代码审阅端/新CI；这仅B3B2A，原发现GETPUBKEY/自动Offer/确认UI/原socket pump及tick、真实I/O与Config/Users归属仍待B3B2B，再B4原UI。目录内部方法供未来worker使用，不可反向同步调用core公共门面，关闭顺序runtime→目录子lane→Store保持。用户无操作任务，待审继续独立实施、阻塞优先修，13E2整体未完成。

B3B2A提交前补查：接近满队列的v1回执不需要出包预留，调整lane与目录一致按0槽处理；确定性注入127个重复包排ACK后，再注入真实对端回执，断言delivery仍更新、127个原包保留，防止背压误关会话。完整同入口再次退出0，计入本次新回归；无新增网络验证。

## 13E2B3B2B发现/公钥交换与原socket（2026-11-30，America/Los_Angeles）

用户告知已验收且必须下一步；实际读Issue#36 Windows正式接收522f03bc，核CI46465035103同SHA、双job success，在codex/task-013e2b3b2b-discovery-pump实施。原UDP入口路由现代发现/GETPUBKEY/ANSPUBKEY到目录及Offer，拒错源/无发现/坏key、不自动信任；旧MacSessionEngine公钥codec移到ChatStore供两路径共用，未用旧session代跑网络。

原MessageCenter新增注册runtime周期pump，通过同udpSocket非阻塞发包、EAGAIN租约保留、永久失败报告、tick/回执复用Chat。Shared新增只读pending期限，出包/租约在receipt或超时后不再补发，无另套重试状态；原recv MSG_DONTWAIT、65536 buffer/60000入口上限。现代网络不落原Config/Users/旧CryptoManager业务分支，配置名复制目录actor。公开生产Start仍关，127.0.0.1:0绑定只在测试构建API。

实际check-ipmsg-core.sh退出0，新真实临时UDP测试：原线程完成发现和双向key exchange、profile回复、显式确认前不可chat，密文实际发送/同封装1秒重试/回执，peer16384字节正文到真实V2及ACK、Stop端口释放；子类errno seam的EAGAIN同租约/永久失败/持续十秒背压超时后绝不补发通过。全旧内核基线保持，92源/nm/语法/diff通过。新增Shared只读C API是本地传输合同，不改wire格式/Windows native ABI。

实际复用build/crypto-python执行check-macos-chat.sh退出0（旧独立Python/双Mac进程/存储信任重启/诊断/CLI完整回归）。默认Xcode Python缺cryptography及初次NSData分配方法编译错误已解决；未装依赖/改策略。测试都是临时Store/合成对端/回环，未读用户身份Store或启动应用/广播LAN/操作Windows端；版本及三个原tests/files修改未提交。

完整新SHA/Issue/PR见发布正文；Windows审代码/Shared只读接口及精确CI。下一MacB3B2C生产启动/单监听与失败回滚、周期上线退出/联系人状态/接收节流，再B4原LanTrans UI，之后实体和附件/12E2/13F。B3B2/B3/13E2仍不整体标完成，用户无操作任务。

## 13E2B3B2C1 独占UDP监听事务（2026-11-30）

B3B2B精确CI46480131290已核实Windows/macOS双job success；PR39尚无正式review，不能称已验收。继续独立增量C1，将原测试桥内socket/bind抽为正式库内部CoreListener类别，保留原MessageCenter单udpSocket、原worker/pump及Stop屏障。先完成所有选项/非阻塞/CLOEXEC/bind/getsockname再发布fd；关闭reuse，端口冲突BUSY、不静默换端口，失败关闭局部fd且不关闭已准备的Store/runtime。pump/worker注册失败沿既有close终止句柄；Stop后的句柄不可重新启动。生产内部方法支持指定网络字节地址及主机字节端口，公开LT_ICStart仍关，不提供运行时身份或生产绑定覆盖。

测试构建loopback入口复用该正式库方法，新增端口占用失败后同句柄成功启动、重复启动BUSY/输出清零、第二socket不能占据活动端点，继续原发现/密钥/密文/回执/16KiB及Stop重绑定。补测选项和已停止runtime拒绝绑定。无生产Prepare、实际客户端或LAN广播；原92源/Windows/版本与三个既有tests/files修改保持。

下一C2：串行生产Start事务整合既有Prepare、明确运行状态/错误，启动回滚；C3：有界周期ENTRY/EXIT与presence/接收节流，最后B4原LanTrans UI。C1只是B3B2C子项，整体生产生命周期与真实Windows互通仍待完成。

实际验证：`bash tools/check-ipmsg-core.sh`退出0（`build/ipmsg-core/check-listener.log`）；新增监听检查和原真实UDP回环全部通过，旧ABI/providers/runtime/timers/crypto/chat/目录基线保持。`git diff --check`通过。旧Chat/codec未变，本轮未重复旧独立Python测试；Windows由新精确CI验证。

## 13E2B3B2C2 生产启动状态与回滚（2026-11-30）

最新独立读取Issue38 Windows正式接收B3B2B完整1f530eb4b4cd31b3931f6bde3dca4d8de374408e、CI46480131290双端success。C1 PR41/Issue40尚无review，精确CI46485093283起初运行/排队；按独立增量继续C2，不称已合并或产品验收。

生产实验库公开Start现在必须先显式Prepare，直接复用C1独占0.0.0.0:2425监听事务、原MessageCenter接收worker及100ms pump，不调用仍被host门槛禁止的原legacy startup（不启动TCP/旧CryptoManager/旧Store）。不自动Prepare，不读第二身份Store，不在本轮运行真实生产入口。已准备过程仍进程单owner。无主动ENTRY/EXIT广播，C3及UI未接，本地running不代表在线、认证或送达。

新增24字节LT_ICState（generation偏移16）与LT_ICGetState，固定宽度/全输出清零/串行只读、无存储或网络副作用。NEW→PREPARED→STARTING→RUNNING；port仅RUNNING发布。重复Start BUSY且保留运行state；队列满在绑定前LIMIT，无新socket。端口冲突BUSY并发listener_bind_failed，回PREPARED保留Store/身份/目录，可原句柄重试。绑定后的pump/worker注册或异常失败由既有Stop屏障等所有work，再关闭fd/目录/Store，FAILED/last_start_error与transport_start_failed；不复活旧runtime，需新句柄。显式Stop清旧事件、发STOPPED，幂等且状态/代次稳定，关闭句柄禁止Start。原select接收线程要求fd<FD_SETSIZE，绑定事务在发布前拒高fd并关闭局部描述符。

测试archive公开Start默认仍阻止网络；新增仅测试编译的EnableStart只允许loopback/临时或指定测试端口，exhaust1/2分别真正填满64timer或16worker槽，再调用同公开Start，生产库没有这些测试API/字段。旧loopback测试入口也走同startTransport。测试不读生产MacIdentity/Store，不绑定2425或广播当前LAN。

新StartupTests覆盖：端口冲突后同句柄重试、运行快照/完整port、并发8线程重复Start+state、Stop屏障/代次/不可重启/释放端口；真实timer满导致pump失败、真实worker满导致pump已登记后worker失败，完整fail-closed、failed诊断、端口释放、新prepared owner在旧失败句柄Free之前可取得Store；队列满不绑定。C11校验新固定ABI；原真实UDP发现/key/显式确认/密文/重试/回执/16KiB基线保持。

下一Mac C3周期ENTRY/EXIT、presence/接收节流与完整B3B2C收口，再B4原LanTrans UI及有界实体互通。附件文件/目录/图片及12E2替换回归/13F仍待。B3B2C/B3/13E2整体未完成，C2不等于产品ready。原92源/Windows app core win7/版本/三个既有tests/files修改保持；未发行，不自动增版本。

实际验证：`bash tools/check-ipmsg-core.sh`退出0，日志`build/ipmsg-core/check-startup.log`，包含新C2及全部旧原内核/真实UDP测试，原92源一致性、生产nm无测试API/旧窗口依赖保持。随后仅补测试断言，单独重编运行C11生产归档测试和StartupTests均退出0：无Prepare生产Start不绑定；FAILED后显式Stop仍发布STOPPED事件。`git diff --check`通过。未改Chat/codec，本轮未重复check-macos-chat；新同SHA双端CI待GitHub创建。

## 13E2B3B2C3 周期发现、presence与接收节流（2026-11-30）

C2 d343568cb470624658bbc227e6406435d92cc19a实现范围已被Windows接收，CI46486267142双端success；C1源码通过但自身Mac CI仍待，整链未最终接收。当前C3复用共享Discovery的10秒ENTRY/45秒过期、源端点EXIT/NOTIFY/离开状态；生产原单socket周期公告、有序Stop屏障后尽力EXIT、独立未认证presence616字节及traffic24字节快照、200全局/160每IPv4/64来源表与诊断节流。信任/Store/Chat仍走既有明确确认路径。

完整实现/边界/测试见 `docs/reviews/task-013e2b3b2c3-presence.md`。实际 `bash tools/check-ipmsg-core.sh` 与 `bash tools/check-discovery.sh`退出0，日志分别`build/ipmsg-core/check-presence.log`/`discovery-c3.log`；原92源、生产符号、全部旧基线及新原socket上线/退出/快照/压力/恢复通过，只有loopback，无生产Store/实际LAN广播或客户端操作。新同SHA CI/Windows审阅待核，三个旧tests/files修改未纳入。下一Mac B4原LanTrans UI接新transport及明确确认控制，再另派有界实体双端发现文字；附件文件目录图片、12E2替换回归/13F仍待，不能称整条任务或产品验收完成。

依赖CI补核：C1 run46485093283随后completed/failure（Windows success、Mac cancelled）；已对原完整beeaf7b297b2443ecbc8ea36301dc011b98454c5执行`gh run rerun 46485093283 --failed`，新尝试queued，未最终通过。此前“仍排队”是旧状态，依赖链等待本精确重跑。

## 13E2B4A 原LanTrans UI接入候选（2026-11-30）

以C3完整879d7ca939f5921fbf010a4e8b1094d3b5defcd2为base，B4尚未整体完成。新增OriginalCoreTransport实现现有SessionClient，编译开关LANTRANS_ORIGINAL_CORE选择原核，原UI布局/品牌/图标/版本保持；既有默认产品构建暂不切换。候选脚本构建原库，完全不链接MacSession引擎，应用原进程单串行拥有句柄/定时drain，显式connect验证IPv4后Prepare/Start；关闭Free走原Stop/EXIT。订阅仅选择输入IPv4对应offer，票据/精确指纹经现有弹窗明确确认，拒绝则关闭；只把已确认所选peer的认证正文交现有消息界面。回调投主队列，UI代次与native事件代次分离，旧回调由现模型隔离。

B4A是接入骨架/候选，不是完整B4：新公开发送接口尚缺包号/请求关联，无法正确套现有“待发/送达/超时”卡片，因此新增SessionClient.supportsTextSend默认true、候选false，候选禁用发送并明确状态；默认旧实现和mock行为保持。文件功能不声明支持。下一B4B先补原核包号/peer关联SEND/DELIVERED/FAILED事件并测试，再接发送与联系人列表/在线呈现；之后才能切默认构建、派有界Windows GUI互通。C3快照此增量尚未显示完整联系人列表，不能称已完成。

实际验证：bash tools/build-macos-original-core-app.sh退出0（/tmp/lantrans-b4-build.log），生成build/macos-original-core-app/LanTrans.app，仅构建/ad-hoc签名，没有启动或调用生产Prepare/广播。原macOS源码/许可证一并打包。独立Swift UIAdapterSmoke编译运行退出0，验证初始化无网络/非法IPv4在Prepare前拒绝/发送门槛。新增tools/check-original-core-ui.sh并接CI。LANTRANS_CRYPTO_PYTHON="$PWD/build/crypto-python/bin/python" bash tools/check-macos-app.sh：模型、现有Swift/C文字双向/重试/重连、C11检查PASS；随后FilePeerTests.py文件传输early EOF退出1，尚未定位，未宣称全通过，用户三个既有tests/files改动保留且未纳入。首次默认python缺cryptography后改用已有虚拟环境，无安装依赖或覆盖配置。git diff --check通过。Windows/原92源/版本不动，无发行。

下一Mac：B4B完成发送事件关联、presence联系人列表、候选回环集成/旧文件失败定位后再切换默认；Windows当前只代码审阅，Issue/PR双处携带完整SHA/base/范围/结果/CI反馈，不运行客户端。总任务文件目录图片/12E2/13F仍待，用户无需操作。

## 13E2B4B 发送关联与presence呈现（2026-11-30）

以B4A完整9908c7a7df856afec5371518dbe7afe0765c22a7为base继续，B4A Issue46未见Windows正式回执，不称已验收或合并。新增LT_ICSendTextTracked输出既有Chat包号，失败先清零；旧SendTextTo及wire格式保持。lane/目录串行复用同一Send，非另建队列/身份/Store。可选coreChatStatus回调带code/peer/packet，Facade用原V2诊断code、十进制包号text与完整peer span承载DELIVERED/FAILED；老测试host无新方法仍走旧报告。没有新增V2结构或网络字段。

候选Swift adapter启用supportsTextSend；明确确认后调用tracked，主线程先completion(request=packet)再发kind5“待发”卡片，draft按原模型成功队列回调清除；入队不是送达。drain仅接所选完整peer的chat_delivered/chat_timeout且能解析UInt32包号，映射原kind7/8，由现有模型更新同generation+packet卡片；失败保留草稿，超时沿旧模型恢复草稿。断开/重连代次过滤保持。接收仍仅发布认证正文。文件不声明支持。

每100ms最多512项presence快照，变化时一次事件到主队列，现有侧栏加“已发现设备（未认证）”名称与在线/离开/离线显示；只读呈现，不点击自动换对端、不自动信任。列表与Chat ready分离，断开清列表。默认旧产品构建保持，只有原核候选启用新实现。

验证：bash tools/check-ipmsg-core.sh退出0（/tmp/b4b-core.log），新增tracked返回packet与原socket实际加密/回执匹配和V2 peer长度断言，全部旧基线/C2/C3保持。首次把候选构建与核心检查同时启动导致同archive写入冲突，已改为串行重跑通过，不是代码失败。旧Swift ModelTests单独编译运行退出0，草稿/容量/旧代次隔离保持；候选构建和UIAdapterSmoke验证tracked能力/非法IP在Prepare前拒绝/未连接或旧generation发送返回5、request0，无生产身份或网络启动。完整旧应用文件early EOF问题沿B4A仍未定位，本轮未重跑整套，不把该失败写成通过。用户原三个tests/files修改保留，未纳入。

当前B4B仍为候选接入，不是产品换核或实体GUI互通证明。下一Mac B4C：候选Swift adapter到真实回环对端的端到端发送/回执/超时/重连测试、联系人与明确确认交互验证，定位旧文件检查失败，再决定默认构建切换。Windows审代码及同SHA CI，Issue/PR双处反馈；不启动客户端、不发文件，用户无需操作。附件授权/文件目录图片、12E2替换回归及13F仍待。

## 13E2B4C 原核Swift端到端与文件失败定位（2026-11-30）

以B4B完整9d3f3c7dc7f54d3c06a04bdd37c27a6d95f633db为base；未核正式验收，依赖PR未合并。新增LANTRANS_ORIGINAL_CORE_TEST分支仅在独立Swift测试二进制启用，使用既有test archive/CoreTesting的Prepare/loopback/公告目标；正式候选仍走真实Prepare/固定2425，不导入测试header/读取测试参数。无新增生产身份或端口override，未启动实际用户应用/读取生产Store或广播LAN。

OriginalCoreIntegration将真实ChatModel→OriginalCoreTransport→原Facade/MessageCenter单socket/runtime→独立Python密码学对端连通，测试两轮UTF8/LF发送/真实回执，首次不ACK等待同密文重发，独立对端重复正文只显示一次；断开重连同Store公钥保持，但已pin仍需新票据明确确认；旧trust offer不能拒绝新代次；第三条不回执，实际10秒超时恢复draft；presence上线及断开清空；最后另连明确拒绝不ready。测试只是无窗口模型/真实UDP loopback，不是截图UI或Windows实体互通。新增check-original-core-integration.sh并接同SHA CI。

文件失败已定位：临时/tmp/lantrans-b4c-clean-tests从git HEAD导出已提交FileIntegration.swift/FilePeerTests.py，复用当前Swift模型和既有test静态库编译file-clean-b4c，完整已提交文件基线退出0（/tmp/b4c-clean-files.log，20交替/大文件/错误授权/恢复等通过）。原工作区完整check-macos-files.sh复跑仍early EOF，首轮base64/0byte成功，第二轮repeat-1使用用户新增encoding=hex；当前MacFiles.cpp parseLegacyRequest明确要求suite0x41900004并base64解码，不支持0x40900004 hex，因此拒绝新fixture。属于新增测试要求暴露旧文件实现能力缺口，不是B4新transport回归；未改/丢弃/纳入用户三个tests/files改动，也未放宽认证校验。后续文件任务需复用已有codec补hex并保持负向向量，不能写整套工作区文件检查已通过。

下一Mac B4D：审阅依赖/精确CI收口，补候选实际窗口/联系人选择/有界实机执行准备，再决定默认构建切换；尚未将默认应用换核。文件目录图片/hex缺口、12E2替换回归、13F仍待。Windows本轮只审实现/测试证据与同SHA CI，Issue/PR双处反馈完整SHA/base/范围/结论/下一方，无需客户端操作。

实际结果：`LANTRANS_CRYPTO_PYTHON="$PWD/build/crypto-python/bin/python" bash tools/check-original-core-integration.sh`退出0（/tmp/b4c-integration-final.log）；`bash tools/check-original-core-ui.sh`退出0（/tmp/b4c-production.log），正式候选构建/无网络smoke保持；clean文件对照退出0，工作区文件新增hex复跑退出1且定位见上。git diff --check通过。未改原内核C代码/Chat协议，未重复全核心回归；新同SHA CI待核。

## 13E2B4D 窗口离线验证与实机准备（2026-11-30）

在B4C完整3d023604dc08e9192e80eddaf4a8cfa9ff9164ec上继续，Issue50暂无Windows回执，CI46493060259最近Windows运行/Mac排队，不能称已验收。默认构建仍不换核。

候选侧栏现在同时显示发现名称、在线/离开/离线与IPv4；当前聊天卡片明确“已确认聊天身份”，不把发现在线当成认证。确认弹窗名称取同peer的presence显示名（没有则回退），仍绑定原票据/完整指纹；手工输入IPv4选择流程保持，发现列表只读，不自动换对端/自动信任。附件不可用提示改为本机功能正在接入，不误称对端能力不足。旧产品默认提示保持。

新增编译隔离LANTRANS_WINDOW_RENDER仅用于fixture渲染二进制，排除真正App入口，使用WindowFixture注入事件、从未实例化SessionTransport/调用生产Prepare或Start。链接production归档仅满足类型/默认参数，不能误写“未链接网络”。模型断言检查联系人状态、明确确认/消息送达及附件禁用；NSHostingView实际离屏渲染现ChatWindow为build/ipmsg-core/window.png（1040x720逻辑点），使用候选包官方icns，人工读取图像检查三状态/地址/消息卡片/草稿区/附件提示。此为真实SwiftUI布局离屏快照，不是运行中的用户窗口或原生弹窗点击测试；没有假称实机验收。新check-original-core-window.sh进入CI。

实机步骤见docs/tasks/task-013e2b4d-device-preparation.md：Windows本轮审查准备计划、回报版本/hash/指纹显示入口与端口冲突，不运行或发送。Mac下一须先核依赖/精确CI，再派独立编号执行任务，固定完整SHA和candidate二进制hash。未来按发现→整指纹核对→少量双向文字→一次断开重连/拒绝→退出端口释放顺序，有失败停在该步；不测附件，不用重启替代诊断。反馈本Issue/PR双处，不混其他repo任务。

下一B4E：依赖审阅/CI收口后，实际候选窗口交互及有界Windows双机执行；本轮只完成离线窗口/模型检查及计划，不启动生产应用/广播LAN/读生产Store。B4整体/默认替换仍未完成。文件hex缺口沿B4C诊断保留（工作区新增hex拒绝，已提交base64基线通过），用户三个tests/files改动未纳入。附件文件目录图片、12E2替换回归/13F仍待。

实际验证：`bash tools/check-original-core-ui.sh`退出0（/tmp/b4d-build-final.log）；`bash tools/check-original-core-window.sh`退出0（/tmp/b4d-window-final.log），已用图像查看工具人工检查最终PNG；`LANTRANS_CRYPTO_PYTHON="$PWD/build/crypto-python/bin/python" bash tools/check-original-core-integration.sh`退出0（/tmp/b4d-integration.log），新地址/显示名映射保持原端到端收发/重连/超时。`git diff --check`通过。未改网络C内核，本轮未重复全核心/旧文件基线；文件hex缺口保持公开，用户既有改动未纳入。

## 13E2B4E 审阅阻塞修复（2026-11-30）

已独立核B4C CI46493060259与B4D CI46494035145各自完整SHA双端success；读取Windows Issue50/52回执：新增范围静态通过但整链未接收，继承PR47/49 P1及PR45 P2。故本B4E改为优先修审阅阻塞，不派实际启动/发送；不因CI绿宣称依赖接收。C1原精确重跑46485093283已success，不再旧称排队。基于B4D211d93b24ecd9ba0099683e095cc84a5a3527f00实施。

P1：新增不可变TrustBinding完整peer/ticket/fingerprint/address/port，随kind3事件进入TrustOffer/弹窗标识，再由ChatModel.confirm原样传SessionClient.trust(offer)。旧默认transport/mock用协议默认适配保留generation旧API；原核adapter的generation-only trust明确不授权。io执行时检查显示binding与当前proposal全量相等及显示fingerprint一致，旧A动作遇B直接拒绝且不pin/不激活/不因旧拒绝关闭B；真正nativeConfirm只使用offer中不可变peer/ticket/fingerprint，不再读取可替换当前提议构造确认参数。TrustOffer.id包含generation/peer/ticket/fingerprint，主线程已收到B时旧A也无法通过模型校验。

确定性Swift原适配层回归：独立Python peer生成的真实公钥DER只在测试中传入；主线程显示真实A后，用io.sync+LT_ICOfferPeer创建同peer新端点B，及另一peer同IPv4的新B两种情况。测试专用holdDrain防定时poll改写fixture，B已安装并将事件排主队列，但主线程仍停留当前stack未交付B；点击A接受，再io.sync排在trust后检查B native snapshot known0/configured0。随后恢复主循环交付B、新B可明确拒绝/断开，再正常连接/双向文字/回执/超时回归。测试hook仅LANTRANS_ORIGINAL_CORE_TEST编译，正式归档/应用无该配置。不是仅mock或仅native接口回归，也不只是跨generation隔离。

P2：保留现代帧校验/已配置端点冲突与来源保护，将32条_discovered容量判断移至LT_DReceive/presence通知及Discovery动作之后，缓存满只拒绝新的key交换缓存/请求，不挡512联系人presence。测试时钟原目录routePacket填满32后第33可见online，40秒更新name/away/last_seen、45秒依旧在线；第33 GETPUBKEY不产生答复/offer或自动确认，证明未扩容key缓存，旧源EXIT/配置冲突/45秒规则保留。

加强B4C独立Python oracle：逐新包断言完整BODY等于两轮中文emoji/LF或timeout draft，同包重试继续回执但只发一次对应入站正文，不重复推进轮次。修正实机准备文档入口顺序：先输入IPv4点Connect明确启动监听，只观察发现保持未确认，再核整指纹和后续文字。Windows只读材料/已占端口及指纹脚本入口仍以Issue52回执为准，不重新启动或运行脚本。

下一执行方Mac在新SHA/精确CI及Windows增量复审接收后，才固定candidate二进制hash并派实际B4F执行卡；当前不派客户端运行。默认构建未切换，hex文件能力缺口/附件目录图片、12E2替换采用回归与13F仍待。用户三个tests/files改动保留未纳入，无生产身份Store读取/实际LAN广播。

实际验证：`bash tools/check-ipmsg-core.sh`退出0（/tmp/b4e-core.log，全部旧核心及新增33联系人回归）；补name精确断言后独立编译运行PresenceTests退出0（/tmp/b4e-presence-final.log）。最终`LANTRANS_CRYPTO_PYTHON="$PWD/build/crypto-python/bin/python" bash tools/check-original-core-integration.sh`退出0（/tmp/b4e-integration-verified.log，含同代次两种真实提议替换竞态/完整正文oracle）。`bash tools/check-original-core-ui.sh`与`bash tools/check-original-core-window.sh`退出0（/tmp/b4e-ui-final.log、/tmp/b4e-window-final.log）；旧ModelTests重编运行退出0（/tmp/b4e-model-final.log）。TrustOffer类型移至共享SessionTransport协议文件，避免独立smoke只编adapter时缺类型。`git diff --check`通过。未重跑文件hex缺口用例，沿B4C证据，不称工作区全部文件检查成功。

## 13E2B4F 固定材料与执行交接（2026-11-30）

Windows已在Issue54/PR55正式接收完整4cd1ac4480da3808a0e26a7877b0f46b37335dd0的P1/P2修复；独立读取精确CI46548445947双端success。未修改运行时代码，基于该完整SHA构建候选并固定到build/task13b4f/同SHA/，不会被普通候选重建覆盖。原版本0.3.4/标题LanTrans Ver. 0.3.4保持，无发行增版/默认替换。

实际`bash tools/build-macos-original-core-app.sh`退出0（/tmp/b4f-build.log），`codesign --verify --deep --strict`退出0；nm核_LT_ICStart/_LT_ICConfirmPeer存在，_LT_MS/LT_ICTest/testReplaceEndpoint不存在。实际exe SHA256=6ebaa802ce90839dfdd42e0bebd7588ebc174207939a1ea717619257d97cda29；zip SHA256=e2ef4e68edc647693b4d7228cd6a14be57bc1e8025e6829051fd4603011c7867。完整manifest见docs/references/task-013e2b4f-materials.json。此docs提交SHA与runtime SHA分开，不要求重建同一候选。

只读lsof核旧IPMessenger PID46819占UDP/TCP2425，其路径为早先原版baseline；未退出/强退或启动新应用。Windows此前Issue52固定材料版本0.3.4、source851d8d98e5d4c2649497800d0f515796bd27570b，task13c2b/windows-baseline/dist EXE SHA256=b4fa87031c75b4ac3ee98d02725f36c9aa568e55599f4372460197def3aff73d，不能与根dist同版本不同hash混用；当前PID/IPv4/材料需执行前重核。

用户当前WindowsIPv4与两端可配合时间已异步询问，尚未收到，不将过去同网确认当作当前地址。B4F执行卡docs/tasks/task-013e2b4f-device-execution.md已写具体双方职责/当前READY回报/后续正常退出旧实例→Connect启动监听且仅发现→全指纹确认→各一条UTF8文字→一次重连拒绝→正常退出释放端口。发现或其他步骤失败停在该步，不循环重启/发送，不派附件任务。

当前完成的是材料固定和交接，不是实机执行或双机验收。Windows接收后先回报精确材料/当前地址/占用READY或阻塞；收到用户可配合信息后Mac协调执行。未运行生产Prepare/读取生产Store或广播LAN。三个用户tests/files修改未纳入，hex缺口/附件文件目录图片、12E2替换回归/13F仍待。git diff --check通过，docs-only无新增代码回归；不能以新文档CI代替runtime已通过的CI或实机观察。

## B4F 实机现场回报与Mac收尾（2026-11-30，America/Los_Angeles）

用户提供Windows192.168.1.7并确认可配合，Mac192.168.1.2。启动前重核固定候选exe SHA256=6ebaa802ce90839dfdd42e0bebd7588ebc174207939a1ea717619257d97cda29，runtime完整4cd1ac4480da3808a0e26a7877b0f46b37335dd0；lsof当时已无旧实例占用，无需退出/强退。打开固定build/task13b4f/同SHA/LanTrans.app，原生窗口标题LanTrans Ver.0.3.4，输入192.168.1.7→Connect后看到Max-Laptop确认弹窗，完整fingerprint53953f6fd5ecfbc55733f0009abbbea6a59bb731e91df3045176df26443170d1。未由Mac agent点击接受；等待Windows/用户核对，不运行旧启动脚本。Mac进程PID93046为唯一UDP2425拥有者，无候选TCP附件监听。

随后用户明确回报“互相认出，并且互相信息文字发送都通过”。Mac agent再次读取实际原生窗口：已连接/Max-Laptop已确认聊天身份/在线192.168.1.7，消息区存在本机送达标记及入站文字。用户回报作为现场证据，与Mac可直接观察事实分开；不复制消息正文进文档。此轮未证明UTF8换行/16384长度/无重复计数/Windows送达标记，也未独立得到Windows实际路径/hash/PID及整指纹对比回执，不从成功文本推断这些细节。

按既定执行卡完成Mac收尾：点断开→实际界面已断开；lsof无2425拥有者；只重连一次→仍出现相同完整指纹的新明确确认弹窗→选择拒绝→界面“已拒绝公钥，未建立聊天”，发送按钮禁用，未再发送。Cmd-Q正常退出，CUA返回App quit；lsof确认UDP/TCP2425无owner且/bin/ps无PID93046。未关闭Windows进程，Windows EXIT/离线观察仍待Windows回执。

已向Issue56/PR57双处发STAGE1-DISCOVERY、STAGE1-OFFER、TEXT-PASS-AND-CLEANUP交接，Windows后续需以repo专属ID补本侧材料及现场观察；不得仅复制Mac回报冒称独立执行。当前结论：基础双向发现/文字用户回报通过，Mac连接/送达入站/重连拒绝/退出端口释放直接观察通过；Windows独立补证待收，未标整体验收或关闭任务。候选默认未替换，附件/hex/目录图片、12E2替换回归及13F仍待。用户三项tests/files修改未动。

## B4G 标准Mac开发包切换原内核（2026-11-30）

用户说明Windows已汇报并要求下一阶段。独立读取Issue56/PR57及总任务近期评论，尚未见新增Windows独立现场回执，保留B4F补证项；不否定用户现场双向文字通过，也不伪写已收齐Windows路径/hash/EXIT/指纹对比。下一阶段可独立推进构建路由，不重启实机。

标准`bash tools/build-macos-app.sh`或`production`现在委托已有原内核builder的default模式，产物仍build/macos-app/LanTrans.app及LanTrans-macOS.zip、bundle ID com.tinkerzyx.lantrans.dev、VERSION.txt和官方图标不变。复用同一原内核UI适配，未另造传输；不链接旧MacSession。显式candidate模式仍输出build/macos-original-core-app并保留独立bundle ID。

旧生产实现保留显式`bash tools/build-macos-app.sh legacy-production`，独立build/macos-legacy-app输出与com.tinkerzyx.lantrans.legacy.dev，防覆盖默认包；`test`入口和旧C ABI/附件回归库不变。PackageTests增加默认包原核Start/Tracked/Confirm符号、禁止LT_MS/测试API/竞态hook、正式bundleID与原mac源码材料断言。原图标/七帧来源/系统依赖/签名/ZIP可执行权限与中文空格路径验证保持。CI旧test模型验证仍用legacy测试库，最终production打包检查现在明确验证新原核包，不能把旧测试库误称新核附件已测。

已知功能边界：新默认开发包仅发现/明确指纹/文字，附件按钮继续禁用并显示正在接入；旧实现文件功能可用性仅由显式legacy构建保留，不声称新默认支持文件/目录/图片或hex。此为开发构建路由切换，不安装/覆盖用户应用、不发行、不合并，VERSION保持0.3.4。原已固定B4F实机材料不变。

实际`bash tools/build-macos-app.sh production`退出0（/tmp/b4g-default.log）；`python3 tests/session/PackageTests.py "$PWD"`退出0（/tmp/b4g-package.log）。`bash tools/build-macos-app.sh legacy-production`退出0（/tmp/b4g-legacy.log），额外nm核旧_MSCreate存在/无_ICStart/测试API，legacy bundle ID正确；两种包隔离。只构建未启动生产应用/身份Store/局域网。本轮不重跑未改网络/Swift全回归；用户三个tests/files修改保留未纳入，工作区额外hex仍是已知缺口，完整文件检查不能报通过。git diff --check通过。

下一Mac B5A复用已有MacFiles/FileGrant/FileWire与原监听/worker的适配，先梳理所有权、授权、取消和单端口规则并实现最小连接桥，再接普通文件/目录/图片；同时定位Windows B4F回执实际链接。Windows本轮只审构建入口/产物隔离及同SHA CI，不运行或发送。默认包切换不等于12E2替换全回归或13F验收完成。

## B5A 附件引擎宿主桥（2026-11-30）

基于B4G e05ed7562ef075a775d63b62a31a8a9d7fd190eb开始附件复用，不另写文件密码学或传输流。MacFiles原先直接借旧Worker事件/stop/generation/nextTransfer/options，现提取内部C++ Host契约、原Command搬到独立MacFileCommands.h，原类型/字段/语义不变。旧Worker通过独立MacFilesSession.cpp适配（所有旧构建入口加入该源），旧Engine构造函数保持兼容；独立Core只编译同MacFiles.cpp+既有FileWire，不链接旧Session网络循环/Worker实现。Engine可借Host或由legacy适配构造拥有Host；声明顺序保证runner先join、State/描述符/cryptor释放、最后ownedHost释放。借Host/keys必须活过Engine。

新增CoreFileHost内部宿主桥：不可变非零generation，原收包transfer号单调CAS分配/不回绕，原引擎仍负责grant/fileID/状态；不建立第二身份/Store/重试。metadata复制入128条/32KiB bounded queue，名称<=256/已完成<=总字节/状态与方向校验，超额fail-closed；cancel同步关准入，Engine析构join后才能销毁Host/密钥。这里只含文件元数据，不存路径或文件正文，不新增公开C ABI。旧Session适配继续原fileEvent/stop/nextTransfer和test-only loopback行为。

本阶段不启用附件：新Host尚未由Facade/目录/Providers拥有，尚未接同Store密钥/原TCP单监听/授权收包到Host事件；不是已可发送文件。现MacFiles仍有自己的listener，不能直接为每peer实例化以争用2425，下一B5B需明确共享listener与原worker所有权、借用同Store/已确认peerkey，原回调生命周期与UDP目的地预算。Capabilities与UI附件按钮保持关闭，hex能力缺口未动。

实际测试：bash tools/check-ipmsg-core.sh退出0（/tmp/b5a-core.log），全部旧核心/原socket回环保持，新FileHostTests用真实原文件runner+CoreFileHost、supported=false验证在磁盘/网络前明确失败、metadata代次/复制/128准入、cancel拒late事件、Engine析构join以及未start时65命令容量fail-closed。CAS小修后独立重编运行FileHostTests退出0。链接检查无legacy Worker/MS依赖。原92源/窗口测试符号门槛保持。

bash tools/build-macos-app.sh test退出0（/tmp/b5a-legacy.log）。用此前从Git已提交版本导出的/tmp/lantrans-b4c-clean-tests/tests/files/FileIntegration.swift/FilePeerTests.py对新legacy归档编译运行（/tmp/b5a-files.log）退出0：20交替/17字节至64MiB双向、错误授权/FI/签名/身份/重放/offset拒绝、.part清理/不覆盖、取消/重连/恢复。没有覆盖用户三个未提交tests/files改动，不能写工作区额外hex测试通过。旧file sanitizer/CLI/session生命周期构建列表同步接适配源，但本轮未执行完整sanitizer/CLI长回归，交精确CI对应检查。git diff --check通过。

下一Mac B5B原单TCP监听/worker与provider-owned key上下文接线，再B5C明确授权取消/普通文件UI、目录图片；Windows本轮代码审阅新Host/析构顺序/legacy兼容/预算及同SHA CI，Issue/PR双处反馈，不需客户端操作或发送。默认新核仍仅发现/文字，未发行，版本/Windows/上游原92源不动；B4F独立Windows补证、hex/12E2/13F继续保留。

## B5B1 原TCP监听与附件密钥上下文（2026-11-30）

以B5A9dcfcaba9da02fdafe40bcd24bd7295aade8cfe6为base，Issue61未见review；随后独立核PR62精确双端CI成功，不当正式接收。当前实现B5B第一增量，完整Facade/目录附件路由仍待B5B2。

CoreListener类别新增TCP事务：局部fd/非阻塞/CLOEXEC/SO_NOSIGPIPE，原MessageCenter.tcpSocket单owner，不开reuse、无fallback端口，bind/listen/getsockname成功才发布；冲突BUSY/输出0且可重试，重复绑定BUSY，原shutdownServer runtime屏障后关fd。fd限FD_SETSIZE以匹配文件引擎select。

同MacFiles新增借用listener构造参数，验证非阻塞stream且fd范围，不新开监听；文件Engine/runner只accept及拥有连接fd，不close借来listener。legacy构造默认仍自持监听，ownedlistener在nonblock失败时关闭以免构造异常泄漏。所有转select的文件连接nonblock前检查FD_SETSIZE，失败沿既有关闭路径。明确要求借listener独占给此Engine且活过Engine，不允许原TCP worker和文件runner同时accept。

CoreFileContext内部C接口新增provider file key租约：规范LT3/publicDER，拒未知/self/变钥，必须已由明确确认路径pin；单provider仅一附件上下文，第二次BUSY/输出null。不自动pin、不导出私钥、不建第二Store。peer key由上下文拥有，ownKey仅借同Store指针；调用者必须先cancel/join Engine，再free context，最后provider。创建/free需沿provider外部串行契约；尚未接Facade，因此不改变实际Prepare/Start/Stop行为或公开客户端API。getter只给内部crypto handle，不给私钥字节。

FileListenerTests实际test provider同Store/key检查、未知peer拒绝→fixture显式确认→file context、相同own公钥/peerDER、第二context拒绝和释放后可重取；原TCP临时loopback占用失败/同对象重试/重复绑定/选项，实际既有文件runner借原fd且无授权offer时拒连接不发数据，cancel/析构join后借fd仍有效，free密钥后原shutdown关闭fd/新连接拒绝。没有将TCP TIME_WAIT误当立即可重新bind；以fd失效/不再接受连接验证释放。首次SO_ACCEPTCONN校验在本机getsockopt失败导致测试异常，已改用可用SO_TYPE/非阻塞/fd校验并由原bind/listen事务保证监听，失败已解决。

初次完整core失败已解决；最终全core检查见追加验证。legacy test app构建通过（/tmp/b5b-legacy.log）。未修改的干净FileIntegration对新legacy归档运行出现line29 precondition失败，next inbound card已入数组导致last.completed不等本次outgoing size；与新hex需求是不同测试竞态。临时/tmp/B5BFileIntegration.swift仅将该断言按outgoing文件名匹配，独立Python完整既有文件基线通过（/tmp/b5b-files-diagnostic.log，20交替/双向大文件/拒错误授权/取消/重连）。这只是诊断对照，不称未修改全基线成功，不覆盖/纳入用户三项tests/files改动；工作区hex缺口保留。下一测试修复需单独最小hunk与用户已有fixture兼容。

当前不启用附件能力/按钮：原MessageCenter TCP帮手、provider租约和借fd引擎已测试，但Facade尚未拥有context/host/runner，未接已确认目录的offer/命令到文件事件/UDP预算。B5B2需实际收包路由和Stop统一归属后，才能B5C授权取消/普通文件UI，再目录图片。没有实机发送/生产Store/2425测试，原92源/Windows/版本保持。Windows本轮审代码/所有权与结果边界、同SHA CI，Issue/PR双处回执；用户无需操作。

最终验证：`bash tools/check-ipmsg-core.sh`退出0（/tmp/b5b-core-verified.log），包含新增FileListenerTests及所有旧核心/文件Host/发现/Chat回环，原92源及生产测试符号隔离保持。旧legacy回归结果按上段失败/临时对照分开，未将其伪报为全绿。`git diff --check`通过。

## B5B2 原核附件路由与停止归属（2026-11-30）

在B5B1完整63994630d1f34c09cc17b207efa40235c0443e8f基础继续；本轮末Issue61/63暂无正式review，不称已验收。新增CoreFileLane由目录串行拥有，借同provider已明确pin的fileKeys、CoreFileHost及既有MacFiles Engine，唯一peer/唯一context/原TCP借fd；不使用旧Session网络循环。暂仅test archive可调用EnableFiles/FileCommand以验证，正式公共Start/Swift UI不激活附件、不修改chat-only能力声明。

目录enable前确认Chat lane存在/固定peer端点，预留64包预算再建单文件lane。真实原收包先匹配已配置来源端点及filePeer，IP2由既有文件引擎检查FILE并按既有签名/UID/重放规则处理，非附件仍回Chat；无配置peer不能启用。operation1/2/3/4映射旧Offer/Save/Cancel/Reject，显式path长度<=4096/NUL拒绝、transfer非零；outgoing只用低63位，incoming保存/拒绝保留高位64位ID，不能截断。命令复制后入原64条/1MiB文件runner队列，无同步磁盘/网络调用到coreQueue。

文件UDP不再从新Host直接sendto：新增Host.sendDatagram，legacy适配保持原fd直发，新CoreHost复制到64包/1MiB bounded queue并保留原10秒待发期；目录为这固定最大队列预留预算（enable时保守room64），与control/Chat共享128包/4MiB限制，文件worker不反向等目录。原MessageCenter pump在file/control/Chat间轮询、同socket发送，EAGAIN保留原wire租约/过期丢弃、系统send不是送达。复用原文件引擎offer重发/ACK，不新造重试协议。

文件host metadata队列在目录tick最多取128条，经可选coreFileEvent传不可变字典→固定Subscription异步准入→Facade V2 kind7/code=file_event/text=本地JSON/peer68字节。generation/transfer/total/completed为十进制字符串保留uint64，state/direction/attribute/error为整数，name为UTF8，不含路径/正文/密钥。此JSON是本地UI事件，不是wire字段；V1/V2结构尺寸不变。测试初次误用NSString unsignedLongLongValue导致异常，已改C++stoull完整64位转换并通过。Swift UI尚不消费kind7，附件按钮仍关闭，下一阶段再公开正式命令与UI。

Facade关闭顺序实际调整为关回调准入/推进代次→runtime stopAndWait（原UDP worker/pump停止）→directory.stopFiles取消/join真实文件runner、释放fileKeys→尽力EXIT→原shutdown关UDP/TCP→目录Chat/Store释放。Engine不再能在fd/key释放后运行；晚旧subscription被既有代次拒绝。File lane单独fail时停止并清队列/租约在后续验证丢弃，原TCP listener由Facade最终Stop释放，不为失败lane重开上下文。生产激活暂未开放。

实际 `bash tools/check-ipmsg-core.sh`退出0（/tmp/b5b2-core-verified.log），扩充DiscoveryPumpTests：原Facade未确认enable拒绝并回滚TCP、确认后唯一文件lane/第二次BUSY、明确选择临时fixture→metadata64位ID77→原UDP泵实际加密offer由独立peer key打开验证FILE、原Cancel回传state6；独立peer构造既有SealFile入站offer经真实原UDP→file路由→state2保留高位transfer、实际ACK、明确Reject回传state8；活动offer下Stop/join。追加TCP释放断言后独立重编运行DiscoveryPumpTests退出0（/tmp/b5b2-facade-final.log），Stop后原UDP和TCP端口可重新绑定。新CoreFileHost测试确认UDP复制/64队列溢出fail-closed；全旧Chat/发现/监听/providers/回调预算保持，原92源/nm测试隔离保持。

legacy test app构建退出0（/tmp/b5b2-legacy.log）；基于上一阶段临时按文件名匹配进度的诊断副本，首次运行在初始canOfferFile断言失败，未得确切原因，不隐瞒或称其通过。增加READY-FILE诊断、未改产品源码再次编译运行独立Python完整既有文件基线退出0（/tmp/b5b2-files-diagnostic2.log，20交替/大文件/错授权/取消重连），初次准备态失败单列待追踪，不以重跑掩盖。未修改/纳入用户三个tests/files改动，hex缺口仍在；未重跑未修改的完整工作区文件用例，不宣称全通过。

`bash tools/build-macos-app.sh production`及`python3 tests/session/PackageTests.py "$PWD"`退出0（/tmp/b5b2-default.log、/tmp/b5b2-package.log），默认新核正式包无LT_MS/测试符号，只有本地构建/回环fixture，无用户应用/实际Store/LAN/文件发送。git diff --check通过，版本/Windows/上游原92源保持。

本增量已可交Windows审核：B5C之前不开放附件。下一Mac B5C公开有代次/peer绑定的文件控制及Swift卡片/授权保存取消，完成真实文件字节回环和hex支持，再目录图片/12E2/13F；对首次legacy准备态失败与既有last卡片竞态保留跟踪。Windows本轮只审所有权/预算/本地事件合同/测试边界及同SHA CI，Issue/PR双处回执，不需实机操作。

最终补充：新Host文件wire过期与原目录租约统一使用CLOCK_MONOTONIC毫秒，避免不同steady_clock epoch混用。空名称错误事件显式编码为空字符串，并新增缺失fixture源返回state7/空name回归。最终全核心/正式包检查见下次追加日志；无实际TCP文件字节传输或产品附件验收声明。

最终命令结果：`bash tools/check-ipmsg-core.sh`退出0（/tmp/b5b2-core-final3.log，最终CLOCK_MONOTONIC/空name错误回归在内）；`bash tools/build-macos-app.sh production`与`python3 tests/session/PackageTests.py "$PWD"`退出0（/tmp/b5b2-default-verified.log、/tmp/b5b2-package-verified.log）。前述失败与诊断对照均保留，不把工作区完整文件测试写成全绿。已到Windows代码审阅交接点，停止继续附件公开API/UI开发，等待本增量复审与CI。

## B5B2R1 取消撤销待发邀请P2（2026-11-30）

用户告知PR66审阅/四份CI成功，独立读完整f7b38215fb995066cd9fef48b21898e9fd3c3d38的review和CI：双端CI46573942360确success，但Windows明确暂不接收，需修取消完成后Host排队/目录EAGAIN lease仍可发旧邀请。故先回修，不进入B5C公开附件。

复用原Engine生命周期：Host新增sendOfferDatagram默认回落原sendDatagram，legacy适配网络行为不变；仅offer及重试发送附本地transfer/offer参数，不改变加密wire。CoreFileHost在outgoing state1分配不可回绕offer epoch并记录transfer；首个offer绑定原packet号，所有队列邀请带transfer/offer/epoch。授权开始state3或同transfer任一终态立即失效并清Host队列中的旧邀请；其他请求的busy/error不撤销当前邀请。ACK/control使用epoch0独立通道，不被普通取消/终态误删。

CoreFileLane取包和目录validWire都按活跃token复核，字段随原lease传递，已借出的EAGAIN包不会因lane仍存在而继续有效。新增router.sendOutbound在真正非阻塞rawsend前再次核lease；文件包通过Host同一mutex保护校验和rawsend，terminal fileEvent也取此mutex，因此不会发生“校验后取消已回state6、随后才send”的窄窗口。生产回调只有有界MSG_DONTWAIT rawsend，不反调目录/coreQueue，顺序actor→Host，文件worker不持锁等actor；Stop仍先等pump/runtime后cancel/join文件线程。原MessageCenter派生patch仅改这次发送门槛及后续hunk新行号，无修改原92源。普通取消不关闭整个文件lane；新transfer/即使重复caller ID的新epoch也不能复活旧lease。

确定性回归DiscoveryPumpTests：原FakeSend seam借TCP+已pin context+真实文件runner，EAGAIN实际持文件邀请lease，发Cancel并轮询到state6，解除背压后assert rawsend调用数不增/旧lease无包；另新offer未lease先Cancel，同样等待state6后pump无包；再新transfer可正常邀请，未关闭lane。FileHostTests逐state3/4/5/6/7/8检查Host排队及held lease失效、ACK保留、无关ID busy错误不误撤、重复ID新epoch不复活旧lease；并发sendCurrent callback被测试门闩暂停时terminal事件不能返回，释放send后才发布终态，证明最终发送屏障。

实际`bash tools/check-ipmsg-core.sh`退出0（/tmp/cancel-core-final.log），含上述新增用例及全部旧核心/原socket/附件路由/停止/预算，原92源和production无测试符号保持；首次fixture字符串误当NSString的编译错误已改NSData显式字节长度后通过。`bash tools/build-macos-app.sh test`退出0（/tmp/cancel-legacy.log）；本轮未重跑有已知准备态/last卡片断言与hex缺口的完整文件工作区基线，不报其全绿。正式包结果见追加。git diff --check通过。

下一Windows对R1新完整SHA/精确CI复审P2，Issue/PR双处反馈；仅代码，不需运行客户端或传文件。接收后Mac才进入B5C公开generation/peer绑定控制/Swift授权保存取消及真实字节流，再hex/目录图片/12E2/13F。用户三个tests/files未提交改动未纳入，版本/Windows/上游原92源不动，无实际LAN或生产Store/用户文件操作。

`bash tools/build-macos-app.sh production`及`python3 tests/session/PackageTests.py "$PWD"`退出0（/tmp/cancel-default.log、/tmp/cancel-package.log），正式原核包/签名/图标/系统依赖/无legacy或test入口检查通过。未启动应用或发送实机数据。

## B5C1 公共文件控制与原Facade TCP字节流（2026-11-30）

已独立核PR68完整dc45f7972a9f64e3e69e650daa50a5eba119152d：Windows接收P2回修/B5B2静态路由范围，精确CI46580156435双端及全部步骤success。不把旧PR66拒收重写为通过，也不当新字节流验收。进入B5C第一增量。

新增LT_ICFilesEnable与LT_ICFileCommand，全部coreQueue串行，显式native handle generation（LT_ICGetState）+完整68字节peer；运行态/代次/已启用filePeer不符NOT_READY且输出0。Enable复用已审单TCP/已配置peer与同Store key租约，失败回滚TCP不伤UDP/chat；只准备本地handler，不广播文件能力/不表示对端已协商。test archive强制loopback，正式固定已绑定UDP端口/ANY，无生产端口身份覆盖。私有test enable改用同helper，旧回归保持。

op1普通文件offer输入transfer必须0，Facade原核分配不复用低63位ID；op2保存/op3取消/op4拒绝输入非零transfer，输出保留包括incoming高位的uint64。path仅1/2使用，显式UTF8长度<=4096、无NUL；2/4绑定已发布当前incoming state2，错误transfer/终态拒绝；metadata缓存先更新再发布UI事件。目录/Engine仍复制命令异步执行，OK只是排队；文件访问/不覆盖/临时文件/授权保持原引擎，不在coreQueue做磁盘I/O。caller必须同时遵守handle生命周期和UI代次隔离，native generation不是UI generation。B5C2才接UI调用。

DiscoveryPumpTests扩展实际TCP路径：publicEnable拒旧generation；已确认peer启用；原Facade选择临时fixture，经原UDP pump出加密FILE；测试peer解析原offer/fileID、用独立peer key封装已有modern文件请求，连接原TCP监听，真实授权后读完整密文并用既有CTR工具解密，逐字节匹配18字节fixture，Facade回state4/completed18。测试使用独立身份/key但复用本项目crypto/codec，不是独立Python密码学oracle。保留原源端点/pin/重放/取消P2回归；Stop后验证TCP不再接受连接，而非TIME_WAIT期间立即可重绑端口。未测新Facade正向保存字节流、覆盖/目录/图片/hex，这些仍待。

公共API回归：旧代次/wrong peer offer输出清零、原核分配ID/缺失源异步state7空名、incoming高位ID state2，错误ID拒绝不影响当前offer，正确公开Reject保持64位ID并回state8。文件lane以发布状态缓存拒绝过期transfer/非pending保存或拒绝，普通取消不关闭lane。真实TCP完成测试首次fixture名含17但实际18，错误固定长度断言已改按actual fixture.size校验后最终全核心通过，非产品流失败。

实际`bash tools/check-ipmsg-core.sh`退出0（/tmp/b5c1-core-final.log），包含新实际TCP stream/公共绑定校验/所有旧回归和原92源/production测试隔离。正式包检查增加FilesEnable/FileCommand符号断言，结果见追加。未改legacy引擎/worker，本轮未重跑存在已知准备态/last-card/hex边界的完整legacy文件工作区；用户三个tests/files改动未纳入。git diff --check通过。无用户应用/生产身份Store/当前LAN或用户文件操作，只有test archive/loopback/临时fixture。

当前不是完整B5C：Swift仍不调用FilesEnable/Command，不消费file_event为卡片，不声明文件能力，附件按钮关闭。下一B5C2接远端能力/本机listener状态协商、不可变代次peer/transfer绑定的Swift保存授权与取消、入站真实字节流/hex及TCP重连/TIME_WAIT恢复验证，之后目录图片/12E2/13F。Windows本轮只审公共C合同/生命周期/实际测试证据和同SHA CI，Issue/PR双处回执，不需实机操作。

`bash tools/build-macos-app.sh production`与`python3 tests/session/PackageTests.py "$PWD"`退出0（/tmp/b5c1-default.log、/tmp/b5c1-package.log），正式默认包FilesEnable/FileCommand符号及无legacy/test入口检查通过。只构建，不启动用户应用。

## B5C2A 公开文件成功流与 TCP 立即重绑（2026-11-30）

上一步 B5C1 的完整提交 d3a77dfe415de2c53eee6f50bf4b3387849e7d39 已获 Windows 在 PR70 正式接收；精确 CI46595187895 双端 success。本增量仅补其指出的公开 API 成功路径/落盘/重绑证据，不称完整 B5C2。

DiscoveryPumpTests 的成功出站改用公开 LT_ICFileCommand Offer，native 分配 ID 与事件一致；原 Facade/UDP/原 TCP 实际送出并逐字节验证18字节。新增签名入站 offer，经公开 Save 指定测试临时目标前确认目标不存在；测试 peer 接收真实 TCP 请求、认证并解析参数，回传17字节密文，Mac 到 state5 后落盘内容逐字节一致。再发不同 packet 的合法 offer，Save 到既有目标必须 state7/error4，内容不变且无遗留 .part。高位 incoming ID 保持完整。

原 TCP 帮手加入 SO_REUSEADDR，处理完成连接后 TIME_WAIT 的重绑；未加 SO_REUSEPORT，UDP 不变。实际成功文件流后 Stop，再用同一原帮手立即 bind 原 TCP 端口；FileListenerTests 另测关闭借监听 runner 后立即重绑，并用第二 owner 同端点竞争必须 BUSY/输出0。并不改变 wire、加密或现有授权规则。

验证命令与结果：
- `bash tools/check-ipmsg-core.sh`：初轮退出0，最终补充“成功流后原帮手立即重绑”断言后的全套结果见本节追加。
- `bash tools/build-macos-app.sh production`：退出0，/tmp/b5c2a-default.log。
- `python3 tests/session/PackageTests.py "$PWD"`：退出0，/tmp/b5c2a-package.log。
- `git diff --check`：提交前检查。

仅 loopback、测试身份和临时文件。peer 用独立密钥但复用项目 crypto/codec，不是独立 Python 密码学 oracle；不是 Windows 实机文件互通。没有启动用户应用、读生产 Store 或向当前局域网发文件。原92源、Windows与 VERSION0.3.4 保持；用户已有三个 tests/files 改动不纳入。既有 legacy 准备态/last-card/hex 缺口仍保留，本轮未重跑完整 legacy 文件工作区，不称全通过。

下一 Windows：只审本增量公开成功流、保存防覆盖、SO_REUSEADDR/单 owner 及精确 SHA 的双端 CI；无需运行客户端/传文件。在本 Issue 与对应 PR 双处回执。接收后下一 owner=macOS，B5C2B：Swift 不可变 UI/native generation、peer、transfer 绑定的附件卡片/明确保存授权/取消，远端能力与本机 listener 就绪；hex、目录/图片、12E2 替换回归、13F 最终验收随后。当前附件按钮仍关闭、不广播文件能力。未合并、关闭或发行。

最终 `bash tools/check-ipmsg-core.sh` 退出0（/tmp/b5c2a-core-final.log），包含成功流后原帮手立即重绑与所有旧核心回归、原92源校验/生产测试符号隔离。`git diff --check` 退出0。正式构建与打包检查对应同一产品源码；最后只追加测试断言和交接文档。

## B5C2B1 原核文件元数据到既有卡片（2026-11-30）

已核 Issue71/PR72 Windows正式接收完整710cc13fda393503beec5e8cc59a9d51e105a8e4；精确CI46600567930双端/所有步骤success。下一B5C2B拆分为可审增量，本次先交事件/卡片身份合同，不称完整附件UI或文件动作接通。

SessionEvent/FileCard增加不可变FileBinding（UI generation、native generation、完整peer、transfer），沿用现有卡片布局和有界100条集合。OriginalCoreTransport识别仅ready且选定peer的file_event，验证当前native运行态/代次，解析本地JSON后转既有kind11；元数据损坏则结束会话，不继续显示不确定卡片。JSON只是本地事件，不是wire。64位字段仅接受数字字符串并直接UInt64转换，不经Double；拒溢出/符号/指数/零ID，限制32KiB、名称4096UTF8字节/无NUL、state1..8、direction0..1（R1修正；原提交误写为1..2）及完成量<=total。

ChatModel只接收当前contact匹配的绑定；已有卡片若native generation/peer/transfer/UI generation绑定不同（包括变回unbound），拒绝更新。legacy事件仍使用nil绑定，原legacy接口与行为保持。正式adapter尚不调用FilesEnable/FileCommand，不协商远端文件能力，附件按钮保持关闭。下一B5C2B2才接不可变动作、明确保存/取消和能力/listener就绪；本轮没有把generation-only旧命令当新核授权入口。

测试在OriginalCoreIntegration增加离线合成metadata/card断言：UInt64.max、超过Double精度的total9007199254740993、中文/emoji保持，错误类型/溢出/格式/大小/旧native/peer/跨代次拒绝，以及同ID不同绑定不能改卡片、正确终态可更新。原独立Python对端继续真实Chat信任替换竞态/重试回执/重连/超时检查；新增文件卡片证据是合成事件，不声称真实native file_event到UI端到端、GUI点击或Windows实机文件互通。初次新增测试变量stale与既有信任fixture重名编译失败，已改名；最终结果见追加。

只用test身份、loopback与临时fixture，未启动用户客户端/生产Store/当前LAN。原92源/Windows/版本0.3.4不变，用户三个tests/files改动未纳入。legacy完整文件基线已有准备态/last-card/hex缺口保留，不以本轮模型检查替代。

下一Windows只审事件映射/64位解析、卡片绑定与legacy兼容、精确CI；在本Issue/PR双处回执，无需启动客户端/传文件。接收后owner=macOS继续B5C2B2，再hex/目录图片、12E2、13F；B4F独立Windows现场补证边界保留，不合并/关闭/发行。

实际命令结果：`LANTRANS_CRYPTO_PYTHON="$PWD/build/crypto-python/bin/python" bash tools/check-original-core-integration.sh` 最终退出0（/tmp/b5c2b1-integration-final.log）；`bash tools/build-macos-app.sh production`、`bash tools/check-original-core-window.sh`、`python3 tests/session/PackageTests.py "$PWD"` 均退出0（对应 /tmp/b5c2b1-default.log、window.log、package.log）；`git diff --check`通过。窗口是离线NSHostingView渲染，未运行网络transport，不是实机点击证据。

`LANTRANS_CRYPTO_PYTHON="$PWD/build/crypto-python/bin/python" bash tools/check-macos-app.sh` 退出1（/tmp/b5c2b1-legacy-model.log）：前段Swift ModelTests、实际legacy聊天/重连和C11均PASS；随后已有用户修改的FilePeerTests在repeat-1的hex出站request读取报early EOF。保留已有hex支持缺口与失败，不删fixture、不纳入用户三项修改，也不称综合检查全通过。此轮只改Swift/本地事件，没有改legacy文件引擎或网络格式。

## B5C2B1R1 真实原核方向合同修正（2026-12-01）

Windows在Issue73/PR74审阅8380ef76bdbfb441e4c5a1aab456b0d40258c216发现P2并暂不接收：原MacFiles::State::event是receiving?0:1，CoreFileLane原样序列化，Swift误收1..2会把合法入站当坏metadata结束会话。精确CI46603091142虽双端成功，但原合成fixture同样写错，不是合同正确证据。本轮先回修，不进入B5C2B2。

解码器按既有native合同仅接受0=incoming、1=outgoing，保留UI outgoing=(direction==1)，不更改引擎枚举/wire/ABI。合成fixture改入站0，非法2；保留精确64位/peer/代次/绑定及错误输入覆盖。

新增同源跨语言回归：仅测试二进制DiscoveryPumpTests的fileEvent读取函数可把真实Facade V2 file_event JSON原文追加到测试输出。check-original-core-integration.sh先清空输出并运行完整check-ipmsg-core.sh，实际公共Offer/Save TCP测试产生JSON；再传路径给Swift集成测试，原文直接过生产OriginalFileMetadata.event及ChatModel。断言实际incoming0的pending/state2→progress/state3→saved/state5同完整绑定/17字节，实际outgoing1生成outgoing卡片。不是用decoder自身手写值产生“同源fixture”；新生成原文来自CoreFileLane/Facade的真实引擎事件。环境变量仅测试源使用，不是生产身份/能力覆盖；输出只在build下，未新增受版本控制build文件。

证据范围：原核实际loopback文件测试与Swift卡片边界在同一检查链内，以JSON回放连接；不是在线adapter文件事件泵到窗口的实时端到端，也不是GUI/Windows实机文件验收。附件按钮仍关闭，尚无FilesEnable/Command UI调用/能力协商；合成图和真实边界分开。原92源/Windows/版本0.3.4不变，用户三个tests/files改动保留。已有hex/legacy综合early EOF失败未修、不报全绿。

下一Windows复审R1新完整SHA及精确CI，反馈同时放本Issue/对应PR。仅审代码/CI，无需启动客户端或发文件；接收后Mac才继续B5C2B2明确动作/保存取消/能力/listener就绪，再hex/目录图片/12E2/13F，不合并/关闭/发行。实际最终命令结果见追加。

最终验证：`LANTRANS_CRYPTO_PYTHON="$PWD/build/crypto-python/bin/python" bash tools/check-original-core-integration.sh` 退出0（/tmp/b5c2b1r1-integration.log），内部完整check-ipmsg-core.sh和实际Offer/Save TCP→原JSON输出、Swift回放边界、原独立Python聊天全通过。`bash tools/build-macos-app.sh production` 与 `python3 tests/session/PackageTests.py "$PWD"` 退出0（/tmp/b5c2b1r1-default.log、/tmp/b5c2b1r1-package.log）；`git diff --check`通过。本轮未重跑已知hex失败的legacy综合文件用例，失败边界保持。

## B5C2B1R2 云端执行预算收口（2026-12-01）

Windows已核R1完整4fe4e9409eabb2b658c04a7e724c22b88686476f的方向P2及真实JSON→Swift/model回归修复正确、无新增源码阻塞，但Issue75/PR76整体暂不接收，需精确最终SHA双端完整CI。直接读取check-run142505607579 annotations确认“The job has exceeded the maximum execution time of 10m0s”；此前“取消原因未确证”现已查明为执行超时，arm64容量排队notice不能替代此原因。原样重跑的attempt2在本轮开始时仍进行中，不把重跑请求当收口。

本增量只将ci.yml macOS job timeout-minutes从10调整20，Windows25不变，步骤/覆盖/源码/测试/依赖均不变。当前完整基线包含多次原核构建及R1新增第二次完整core运行，以保证每次新鲜真实metadata；选用足够有界预算保留这些检查，避免为了提速依赖旧产物或删覆盖。20分钟为上限，不是期望耗时；后续可独立优化重复构建，但不在本CI收口夹带测试链改写。

本地只核配置差异及git diff --check，不重跑未变产品代码；R1本地全核心/真实JSON边界/原核聊天/正式包成功证据保持。实际结果由新完整SHA的云端双端CI判定，运行中/取消/单平台成功均不称全通过。用户三个tests/files改动不纳入，原92源/Windows/版本0.3.4不变。既有本地hex综合early EOF失败边界仍保留。

下一Windows审本预算差异、新精确SHA及完整双端CI，在本Issue与对应PR双处回执；须结合PR76已核源码范围，不把父PR的10分钟取消当成功。仅代码/CI，无需启动客户端或发文件。接收后Mac继续B5C2B2动作/保存取消/能力/listener就绪；附件按钮仍关闭，hex/目录图片/12E2/13F与B4F补证待后续。不合并、关闭或发行。

## B5C2B2A 不可变卡片动作与公开取消（2026-12-01）

已独立核Issue77/PR78：Windows正式接收442eec369de24d0851f76b7f9b618f3e95f7867c，精确CI46611819190双端success。R1方向P2及R2预算收口，继续B5C2B2首个可审增量；旧PR74拒收/10分钟超时历史保留。

SessionClient增加显式FileBinding动作方法，默认拒绝、绝不降级到旧generation-only接口。OriginalCoreTransport在串行io上缓存最近100条原核文件metadata（先更新缓存再emit），命令只接受当前ready/handle、UI代次、native运行态代次、选定完整peer、同transfer缓存绑定，以及有效活动状态。Save/Reject只能入站direction0/state2，Cancel限state1..3；转公开LT_ICFileCommand并保留完整uint64和UTF8路径长度，错误输出0。Stop释放handle并清事件缓存。原generation-only文件方法仍不授权新核。

ChatModel新增带FileCard快照的动作，复核当前代次/同ID完整binding；ID-only不能操作bound卡片，当前状态不再pending则Save/Reject拒绝，终态/断开拒绝。LanTrans既有卡片的保存、拒绝、取消按钮传快照，NSSavePanel回调保留打开时的FileCard，不按回调时的新ID/新绑定推断授权。原引擎继续检查不覆盖/路径/请求。legacy nil绑定仍走既有接口，无新native ABI/wire格式。

测试两层：synthetic BoundFileClient验证明确选定目标传完整绑定/路径，未选择无动作、同ID换native绑定后旧panel不能保存、ID-only不降级、状态/断开拒绝以及Cancel路由；真实test-only enable/publicOffer产生原核file_event→adapter缓存→model卡片，错误UI/native/peer/ID绑定均输出0拒绝且邀请保持state1，正确卡片Cancel走正式公开C API并回state6，终态重复拒绝。Python对端只认证并忽略此测试邀请，不打开TCP/不取文件；保留独立密码学聊天回归及R1真实JSON回放。

本轮实际完整集成检查退出0（/tmp/b5c2b2a-integration.log，含全check-ipmsg-core与公开Offer/Save TCP/JSON/聊天及新增动作）；直接以check-macos-app.sh同编译参数重编运行legacy ModelTests退出0，链接既有build/macos-app-test/libLanTransSession.a，不声称重建/通过完整legacy文件基线。其已知用户hex early EOF/准备态/last-card缺口保持。本轮不运行已知失败的完整文件工作区，用户三项tests/files不纳入。

范围：已连卡片动作与新核命令入口，生产仍不调用FilesEnable、不声明远端能力，源文件选择/图片入口不启用。只有test-only函数可本地Enable/Offer且测试归档限制loopback；正式无测试身份/端口/能力覆盖。真实Cancel证明在线原事件泵→卡片→命令，Save/Reject在本轮是模型路由/状态证据，真实新adapter正向Save/Reject及现场GUI尚待；底层公开Save字节流仍按B5C2A证据。下一B5C2B2B接能力/listener就绪、明确源文件选择的不可变会话绑定、在线保存/拒绝与重连，再hex/目录图片/12E2/13F。原92源/Windows/版本0.3.4不变，无用户客户端/生产Store/当前LAN/用户文件操作，B4F补证边界保持。

下一Windows审完整新SHA的动作快照/队列状态/取消及legacy兼容、测试边界和精确CI，在本Issue和对应PR双处回执。只静态审阅/CI，无需启动客户端或传文件；接收后Mac继续B5C2B2B，不合并/关闭/发行。正式包检查结果见追加。

最终 `bash tools/build-macos-app.sh production`、`bash tools/check-original-core-window.sh`、`python3 tests/session/PackageTests.py "$PWD"` 均退出0（/tmp/b5c2b2a-default.log、window.log、package.log）；`git diff --check`通过。窗口检查是无transport离线NSHostingView，不冒称实际GUI操作。legacy ModelTests实际命令：`xcrun swiftc -swift-version 5 -target arm64-apple-macosx12.0 -parse-as-library -D LANTRANS_GUI_TEST -import-objc-header tests/session/SessionTest.h macos/SessionTransport.swift macos/ImagePreview.swift macos/ChatModel.swift tests/session/ModelTests.swift build/macos-app-test/libLanTransSession.a -lc++ -framework Security -framework CoreFoundation -framework IOKit -framework ImageIO -framework CoreGraphics -framework Combine -o build/macos-app-test/model-tests`，随后 `build/macos-app-test/model-tests` 退出0。

## B5C2B2B1 新适配层在线保存/拒绝与重连（2026-12-01）

已核Issue79/PR80正式接收1c215b821bd27dada4cc26c2708e23dc1a5fcc43，精确CI46616409964双端及所有步骤success。继续B5C2B2B，先补在线文件证据B1，再B2接能力/listener就绪和不可变源选择；不因已有底层保存证明便直接启用按钮。

新增独立Python FileOracle，复用现有协议oracle的pack/parse/签名验证和cryptography，不调用产品文件codec/crypto，不导入用户未提交的tests/files。Python生成真实签名IPDict FILE offer，接收/认证Mac真实TCP请求、核UID/command/offer/fileID/offset，按请求key/packet IV逐字节发送17字节CTR流。仅临时身份、loopback、隔离目录；临时标记文件用于两测试进程阶段同步，保存前未见明确授权标记就收到TCP则失败。

Swift测试走真实已确认peer、原MessageCenter/runner、live adapter drain→metadata cache→ChatModel卡片→bound公开C API：Reject到state8；明确选择新临时目标Save到state5，落盘17字节与独立Python明文一致；第二合法offer保存到既有目标state7/error4，原内容不变且无.part。Stop/重新连接/重新确认身份后，以test-only helper重新Enable新的文件context，再从独立对端真实收存17字节；旧显示卡片及旧绑定动作不能操作新会话。

只新增测试及编译隔离的testEnableFiles帮手，不改变正式产品行为/原核wire或枚举。test helper在LANTRANS_ORIGINAL_CORE_TEST内，正式仍不Enable/广播能力/启用源选择/图片按钮。test-only Enable不代表能力协商通过，也不是Windows实机或GUI保存panel点击验收。原核到model的在线Save/Reject/Cancel/重连已由此检查覆盖，源选择授权/能力/listener就绪仍明确待B5C2B2B2。首次测试helper命名pending被已有SessionEvent局部变量遮蔽而编译失败，已改waitFileOffer，最终结果见追加。

已有legacy完整工作区hex early EOF/准备态/last-card和B4F现场补证边界保留，不跑/不称完整工作区全绿。用户三个tests/files修改不纳入，原92源/Windows/版本0.3.4不变；无用户客户端/生产Store/当前LAN/用户文件操作。不合并关闭发行。

下一Windows仅审独立oracle/实时adapter动作、保存落盘/防覆盖/重连及测试隔离/完整精确CI，Issue及对应PR双处回执，无需启动客户端或传文件。接收后Mac做B5C2B2B2能力/listener就绪与源选择授权，后续hex/目录图片/12E2/13F。

最终命令结果：`LANTRANS_CRYPTO_PYTHON="$PWD/build/crypto-python/bin/python" bash tools/check-original-core-integration.sh` 退出0（/tmp/b5c2b2b1-integration-final.log，含全核心/真实文件/JSON/原独立聊天及新增在线Save/Reject/重连）；`bash tools/build-macos-app.sh production` 与 `python3 tests/session/PackageTests.py "$PWD"` 退出0（/tmp/b5c2b2b1-default.log、/tmp/b5c2b2b1-package.log）；`git diff --check`通过。只测临时fixture，不启动正式应用；UI布局未改，本轮未重复离线渲染或已知hex失败的完整legacy文件工作区。

## B5C2B2B2 源选择快照与能力启用合同（2026-12-01）

已核Issue81/PR82正式接收0a8ff178467808d308276e6e7be06ecb60c7c52f，精确CI46622744689双端/全部步骤success。继续源选择授权；能力启用涉及既有wire字段，先写明输入合同并交审，生产启用留B5C2B2B3，不将公告options直接当授权或虚报整个能力阶段完成。

新增FileSourceBinding(UI generation/native generation/peer)，与具体transfer的FileBinding分开。SessionClient有显式bound offerFile入口，默认拒绝；原核client声明requiresBoundFileSource，generation-only offer不能降级。ChatModel只在当前明确文件就绪快照下捕获source，在选择返回时复核完整source/当前peer/代次/可发状态；NSOpenPanel闭包保留打开时快照。native adapter的io上再复核ready/handle、当前已Enable文件context代次、原核运行态代次和peer，最后公开LT_ICFileCommand Offer分配ID，错误清输出。Stop清context代次。legacy保持nativeGeneration0的本地快照/旧接口，旧ModelTests单独重编运行验证。

本地kind13只是Swift内部就绪事件合同，携完整source才可使bound client的模型fileSupported=true；普通文字kind4(exitCode1)不再能启用原核附件，身份/peer变更、断开/结束清source。正式adapter本轮没有发送kind13，仍不调用FilesEnable，不广播文件能力或开启附件按钮。测试显式合成就绪通知绑定真实test-only Enable结果，不能称远端能力协商已通过。

测试：假client验证同UI代次但native context换代后旧选择拒绝、完整source与目标路径传递、ID-only offer不降级；真实已Enable测试context，经生产offerFile→公开C API分配ID→live adapter卡片→Cancel，错误UI/native/peer源绑定输出0拒绝；重连后旧source直接到adapter也拒绝。前轮独立Python在线Save/Reject/防覆盖/重连与全核心/信任/聊天回归保持。最终命令结果见追加。

### 待审的能力启用合同（下一B5C2B2B3）

- 现状：CorePeerDirectory公告固定0x03c00000，密钥请求/回答为0x40500004；CoreProvidersDecodeAnswer只输出DER、丢弃capabilities。共享Discovery声明options informational，不能凭联系人行给出“文件已协商”。原Windows ipmsg.h既有FILEATTACHOPT=0x00200000、CAPFILEENCOPT=0x00040000、CAPIPDICTOPT=0x02000000，属于不同字段/能力，不能混同公钥回答的加密套件位。
- 下一步在原核目录保留与确切peer/端点/key ticket绑定的远端能力，按已有协议做能力判断，不在Swift重新解析原始wire。未知/不匹配/能力不足不启用；本机只有LT_ICFilesEnable真正成功、同native代次/peer持有listener/context才发kind13。打开TCP失败保留文字会话，发明确不可用状态，不声称可收文件。
- 本地公开能力/对端回答只能反映已就绪且受支持的真实功能；file lane停止、peer/端点替换、Stop/旧代次必须撤销源快照并禁用动作。仅普通文件，图片/目录不随普通文件开关自动宣称完成。现有hex request缺口需在正式双端文件验收前解决并单列测试；保留输入预算/签名/同Store pin，不绕过原授权。
- Windows本轮除审源选择代码/精确CI，请核以上既有位与Windows真实能力路径，反馈所需能力组合/拒绝降级和listener失败边界；只静态审阅，无需客户端或用户文件。下一Mac依回执实现native readiness/生产接线，不把此设计稿当已实现。

无用户客户端/生产Store/当前LAN/用户文件操作，原92源/Windows/版本0.3.4不变，用户三项tests/files不纳入。既有legacy hex early EOF/准备态/last-card与B4F补证仍保留，不称完整工作区全绿。不合并关闭发行；下一Windows在本Issue/PR双处回执后Mac做B5C2B2B3，再hex/目录图片/12E2/13F。

最终验证：`LANTRANS_CRYPTO_PYTHON="$PWD/build/crypto-python/bin/python" bash tools/check-original-core-integration.sh` 退出0（/tmp/b5c2b2b2-integration.log，含全核心/真实Offer/Save/拒绝/取消/重连/源快照与原独立聊天）；`bash tools/build-macos-app.sh production`、`bash tools/check-original-core-window.sh`、`python3 tests/session/PackageTests.py "$PWD"` 退出0（/tmp/b5c2b2b2-default.log、window.log、package.log）；`git diff --check`通过。legacy ModelTests使用既有build/macos-app-test/libLanTransSession.a，以check-macos-app.sh相同swiftc参数重编并运行退出0（/tmp/b5c2b2b2-legacy-model.log）；未重建或宣称完整legacy文件工作区通过。窗口为无transport离线渲染，未实机点击源选择。

## B5C2B2B3A 原核能力观察与字段绑定（2026-12-01）

已核Issue83/PR84正式接收89a7053c8a54ca0414dbb018c413f13c930308d6，精确CI46630361550双端全steps success。依Windows完整合同开始B3，先实现原核能力观察A，再B处理真实listener/Enable/撤销及UI；本增量不把字段观察当授权/本机就绪。

复用ChatStore原公钥回答解析，增加可选capabilities重载，保留原两参C++方法与原校验/导入行为；新CoreProviders解码函数仅在完整回答/DER有效后输出原始uint32套件，失败cap清0。CorePeerDirectory收到真实v1 key answer后，在原offerPeer pin/端点检查成功的确切记录保留crypto mask。host options仍来自独立Discovery，绝不从其推导crypto。记录已有peer/key/address/port/ticket，另加不回绕cap_revision，crypto/有效presence变化、EXIT等推进；畸形回答/变端点/不符key清crypto，错误来源回答不覆盖。

新增只读公共LT_ICGetPeerFileCapabilities：显式generation+peer68字节，48字节固定宽度快照，含原options/crypto、native generation/ticket/revision/端点及分层flags：confirmed pin/lane1、同端点online2、host附件+加密附件+IPDict组合4、现代RSA/AES256/SHA256/IPDICT_CTR8、legacy RSA/AES256/SHA256/PACKETNO_IV16。它不打开TCP、不Enable、不广播、不发UI ready，不改变原FilesEnable/Command合同；所有flags齐也不能当本机已就绪或文件授权。旧generation/未知peer失败清整个输出，C11静态验证48字节及revision偏移32，正常包验证新符号。

真实报文回归扩展DiscoveryPumpTests：Windows既有参考65920006原样保留、confirmed前不置pin flag；同确认ticket/端点分开测试synthetic41d00004与完整host flags、错误来源回答无修改、40500004缺PACKETNO_IV、畸形回答撤crypto但保chat、host附件能力丢失、EXIT/重新ENTRY、端点替换清绑定，revision变化及旧generation全输出0。使用真实原收包/目录/Facade查询，不是只手写JSON。原全核心、独立Python在线文件/聊天与绑定回归保持。

### Windows下一项能力向量配合（B3A-W1）

仓库tests/protocol/crypto-capability-reference.txt及crypto-reference.md记录真实Windows GetCapa导出65920006；该值与现代40500004掩码交集是40100004（缺IPDICT_CTR），与legacy40900004交集完整。不能把synthetic41d00004当实际Windows回答。请Windows用已有合成keys/导出工具，核当前EngineService/消息路径在IPDict配置下实际发送的公钥回答/EC，以及现代IPDict与legacy0x60/0x62文件请求的套件位与编码，提供对应可核查fixture/命令/源码位置，说明是否在GetCapa后另OR IPDICT_CTR、配置/路径差异。不启动生产客户端、不读生产Store、不发LAN或用户文件；无需用户配合。若需新增fixture，独立Windows提交/PR关联本任务和精确SHA，反馈位置本Issue及对应PR，不混其他repo。

本轮只做观察和能力失效标记，尚未以revision门控/撤销活动file context、关闭或恢复TCP，也未自动调用FilesEnable、发布kind13或启用按钮。端口冲突保文字/撤销直接旧动作/恢复快照、图片独立禁用等仍为B3B要求；不得以旧原listener占用用例冒充本能力就绪集成已测。现有hex缺口、legacy准备态/last-card/early EOF及B4F补证保留，目录图片/12E2/13F待后续。

原92源/Windows/版本0.3.4不变，用户三项tests/files不纳入；只有测试身份/loopback/临时fixture，没有用户应用/生产Store/当前LAN操作。不合并关闭发行。下一Windows审新API/字段来源绑定/负向回归/精确CI并提供B3A-W1向量，在本Issue及对应PR双处回执；接收后Mac做B3B真正就绪与撤销接线。实际命令结果见追加。

最终命令结果：`LANTRANS_CRYPTO_PYTHON="$PWD/build/crypto-python/bin/python" bash tools/check-original-core-integration.sh` 退出0（/tmp/b5c2b2b3a-integration.log，含全check-ipmsg-core及能力报文/在线文件/源绑定/独立聊天）；`LANTRANS_CRYPTO_PYTHON="$PWD/build/crypto-python/bin/python" bash tools/check-macos-chat.sh` 退出0（/tmp/b5c2b2b3a-chat.log，旧两参codec/Store/聊天路径）；`bash tools/build-macos-app.sh production` 与 `python3 tests/session/PackageTests.py "$PWD"` 退出0（/tmp/b5c2b2b3a-default.log、package.log）；`git diff --check`通过。最后仅补confirmed前flag负向断言及整理头文件注释，按check-ipmsg-core.sh同clang++参数重新链接运行DiscoveryPumpTests退出0（/tmp/b5c2b2b3a-capabilities-final.log），未并行读写原核归档。未重跑已知hex失败的完整legacy文件工作区，不将旧聊天通过扩大为文件全绿。

## B5C2B2B3AR1 自然离线能力修订号P2（2026-12-01）

Windows在Issue85/PR86审完整2db7b3fac358ae89639d8b525d2478ce4818a3d8暂不接收：LT_DTick自然45秒离线只清online、未推进cap_revision，不能给下一就绪/撤销层提供一致失效版本。本轮先修P2，不进入B3B。旧CI46637392579交接时仍运行，不称父提交已验收。

CorePeerDirectory::tick在生产Discovery在线状态确实变化的原分支，按该contact的peer调用现有updateCapabilities(peer,nil)，推进revision并沿用不可回绕处理；保留crypto/ticket/host选项。只有状态变化推进，读取和同状态重复tick不任意加版本；EXIT的已有分支保持。

PresenceTests沿用既有TimedDirectory测试时钟和真实生产routePacket/Directory/Discovery状态：测试providers/独立临时Store、真实ENTRY及有效41d00004公钥回答/确认pin形成flags31观察；无EXIT/新报文，last_seen=1，time45000仍在线且revision不变，time45001自然离线，online清零/revision增加而ticket/crypto/options保持；重复读取及time45002 tick版本稳定，time45003 ENTRY恢复全观察且revision再次增加。无需等待45秒或实体LAN，不增加生产身份/时钟覆盖。

### B3A-W1状态与后续策略修正

Windows反馈为STATIC_ONLY：尚未运行导出工具或新增向量/提交，不能称W1完成。静态核GetCapa和v1公钥回答/签名EC保留65920006，未见本机cap额外OR现代CTR；现代envelope EF固定含CTR与声明EC是不同字段。Windows普通文件实际路径多为legacy0x62，0x60用于对应模式，body套件AES256|PACKETNO_IV，envelope41900004/base64或40900004/hex。故B3A的现代flag8仅表示声明中该位存在，缺它不能反推Windows不支持现代格式，也不能把全部flags31作为最终双端就绪政策。下一B3B必须依据真实路径/向量确定，不要求错误套件使真实Windows永久不就绪、不以synthetic41d00004冒充Windows声明、不回退无认证明文/SHA1；hex缺口仍须真实修复。

Windows下一步复审新完整SHA/精确CI及自然超时回归，在本Issue/对应PR双处回执。W1另请用已有合成keys/导出路径补实际回答EC及0x60/0x62两种编码fixture，反馈可核命令/源码位置/独立PR，仍不启动生产客户端/读Store/发LAN或用户文件，无需用户配合。接收及字段证据明确后owner=Mac做B3B真实Enable/listener/修订号门控与撤销、失败保文字/恢复、图片独立禁用，再hex/目录图片/12E2/13F。

原92源/Windows/版本0.3.4不变，用户三项tests/files改动不纳入；既有legacy hex/准备态last-card/early EOF和B4F补证边界保持。仅test身份/隔离Store/loopback或内存路由；正式不Enable、不广播能力、不发kind13或开按钮，不合并关闭发行。实际最终命令结果见追加。

最终命令结果：`bash tools/check-ipmsg-core.sh` 退出0（/tmp/b5c2b2b3ar1-core.log）；`LANTRANS_CRYPTO_PYTHON="$PWD/build/crypto-python/bin/python" bash tools/check-original-core-integration.sh` 退出0（/tmp/b5c2b2b3ar1-integration.log，含全核心/新增确定性超时及原在线文件/源绑定/独立聊天）；`bash tools/build-macos-app.sh production` 与 `python3 tests/session/PackageTests.py "$PWD"` 退出0（/tmp/b5c2b2b3ar1-default.log、package.log）；`git diff --check`通过。只修离线状态分支/测试，未重跑已知hex失败的完整legacy文件工作区，未声称其通过；未新增Windows向量。

## B5C2B2B3AR2 离线窗口检查有界诊断（2026-12-01）

Windows已核R1完整c47bc4183ac7cfa3ce5060434decf55f4840c5de自然离线P2源码修复，但CI46640335351最终cancelled：Windows全steps成功，macOS在离线window步骤耗尽20分钟。直接读取check-run142617504008 annotations确认20m0s执行超时；job时间显示该步骤11:52:56开始后未完成，旧脚本同时包含swiftc与渲染binary、无阶段输出，不能据此断言卡在编译还是AppKit/布局/绘图，也不能说后续集成/综合检查成功。

本增量不再提高总job预算（仍20分钟）。新增POSIX run-check-stage.py：命令argv直接执行、独立session/process group，日志立即输出stage/deadline/elapsed；compile180秒、render60秒，超时124，原非零退出码保留。失败、超时及TERM/INT取消清理本次自建进程组，先TERM等最多3秒再KILL并回收直接子进程；清理期间屏蔽二次TERM/INT，不扫描/终止其他应用或runner。普通失败也清残留子进程。window步骤另有6分钟CI上限，保留完整编译和真实NSHostingView/位图/PNG验证。

WindowRender加标准错误即时阶段日志：app-init/app-ready、icon-load、activation-policy、fixture-model、hosting-view、window-create、layout、bitmap-allocation、cache-display、png-encode/write、cleanup/complete。输出仍为真实窗口PNG，运行前只移除build/ipmsg-core/window.png旧生成物，避免失败时复用旧图；不生成替代图片或跳过布局。fixture明确设置window不自动release、清contentView/close及model.shutdown，仍不实例化网络transport或生产Store。

新增CheckStageTests合成子进程：成功输出/退出0、退出7保持、失败父进程遗留子进程的清理、忽略TERM的父子进程超时124及取消143，验证无仍运行fixture进程（僵尸视为已终止）；每例有外层时间界限。测试只在检查自身临时目录/自有process group，不用pkill/宽泛PID扫描。window脚本每次执行这些检查后再编译/渲染，未删旧模型断言/图像输出。

本地 `python3 tests/session/CheckStageTests.py` 初版退出0；完善普通失败子进程清理后，最终 `bash tools/check-original-core-window.sh` 退出0（/tmp/b3ar2-window-final.log），完整新fixtures均通过，compile1.6秒/render0.7秒。`bash -n tools/check-original-core-window.sh`、`git diff --check`通过；检查新PNG签名/IHDR为2080x1440、196115字节。旧版记录 /tmp/b3ar2-window.log 亦退出0，不将旧版结果冒充最终版。本轮没有本地复现云端卡住，根因仍待新云端日志确认；本增量保证卡住及时失败/定位，不把本地成功当新head云端收口。

只改检查工具、fixture、workflow与文档，产品/原核P2源码/Windows/原92源/版本0.3.4不变；本地未重跑未变产品全套，新完整SHA云端须跑全部。用户三项tests/files不纳入，legacy hex/准备态last-card/early EOF和B4F补证保持。无用户客户端/生产Store/LAN/用户文件操作；正式附件仍关闭。

下一Windows审有界runner/自有进程清理、阶段日志、实际渲染覆盖及新精确SHA完整CI，在本Issue与对应PR双处回执；失败按新stage反馈，不能仅将总预算再次增加。W1仍STATIC_ONLY/实际Windows合成向量待独立提交，EF/EC字段分层不改。CI及R1范围接收且字段证据明确后Mac再B3B实际就绪/Enable/旧动作撤销/图片隔离，再hex/目录图片/12E2/13F。无需启动客户端或用户配合，不合并关闭发行。

最终复核：补充NaN/Infinity/0/负deadline在启动前拒绝的用例后，`bash tools/check-original-core-window.sh` 再次退出0（/tmp/b3ar2-window-verified.log，含最终runner fixtures、compile1.6秒/render0.7秒及真实PNG），`git diff --check`通过。此为有界检查/诊断收口的本地证据；新head完整云端结果仍须另核，不标CI成功或R1正式接收。

## B5H1 既有legacy hex请求兼容收口（2026-12-01）

已核PR90/Issue89正式接收4c7a3de460220abb888f839d19055110133ccef8：能力观察/自然离线P2/有界窗口诊断在该head收口，精确CI46647713145双端全steps成功。B3B仍依赖Windows W1真实向量（当前STATIC_ONLY），为继续推进，提前处理计划内独立hex缺口，编号13E2B5H1；不替代W1/B3B验收，不开启正式附件。

MacFiles::parseLegacyRequest原只接受41900004/base64，现接受既有Windows40900004/hex。复用已有number(hex)严格解析每个字节对，输入非空/偶数/至多2048字符；分派仅按精确419或409值，后续wrapped/signature256字节、CBC ciphertext非空/16字节对齐/<=1024、同UID/端点/pin、RSA2048 unwrap、AES256-CBC packet IV、SHA256/NUL、授权grant和连续CTR文件体全保持。没有增加协议/算法或NOENC/SHA1/plaintext回退，现代IPDict路径不变；同时覆盖大写hex0x60与小写hex0x62。

新增受版本控制的独立Python OriginalCoreLegacyFileOracle，复用既有测试oracle的pack/parse/cryptography primitives，不用产品crypto/codec或未提交tests/files。真实live adapter源选择/公开Offer发原核FILE，对端构造legacy CBC请求，认证后读连续CTR（0x62含加密header、0x60直接body）。base64/hex ×0x60/0x62 ×0/900字节JSON命名fixture共8组逐字节一致，native state4/completed正确，消耗后重放无字节。hex0x62/900另测odd/非hex/错误RSA长度/超大cipher/不支持suite/编码标签混淆/签名/身份8类拒绝无源码字节，随后正确请求仍成功。此独立Python证据不等于W1真实Windows导出fixture。

验证：`LANTRANS_CRYPTO_PYTHON="$PWD/build/crypto-python/bin/python" bash tools/check-original-core-integration.sh` 退出0（/tmp/b5hex-integration.log，内含全核心、8组真实原核legacy矩阵、负向及已有在线保存/拒绝/取消/重连/源绑定/独立聊天）。`bash tools/build-macos-app.sh test` 退出0（/tmp/b5hex-legacy-build.log）。基于当前工作区用户三项既有fixture改动，`LANTRANS_CRYPTO_PYTHON="$PWD/build/crypto-python/bin/python" bash tools/check-macos-files.sh` 和同前缀`bash tools/check-macos-images.sh` 均退出0（/tmp/b5hex-files.log、images.log），20交替/双向0/17/65537/64MiB、0x60/62/base64/hex、授权拒绝/目标不覆盖/取消超时重连及PNG/JPEG/GIF/BMP字节/预览检查通过。此前明确的hex early EOF本轮不再复现；历史last-card/初始准备态偶发问题未作为已修复，不因本轮通过宣称长期稳定。

`bash tools/build-macos-app.sh production` 与 `python3 tests/session/PackageTests.py "$PWD"` 退出0（/tmp/b5hex-default.log、package.log）；git diff --check通过。工作区三文件tests/files/FileIntegration.swift、FilePeerTests.py、ImagePeerTests.py完整保留，不stage/不改写/不纳入PR；本地工作区测试结果与新增可在干净CI复现的独立矩阵分开报告。没有把未提交fixture称作本PR的云端覆盖。

只改复用MacFiles公共解析分派及原核独立测试，原92源/Windows/版本0.3.4不变；无用户客户端/生产Store/当前LAN/用户文件操作。旧图片回归通过不等于新原核Swift图片入口已启用或目录/Windows实机已验收，正式附件按钮仍关闭；B4F现场补证保持。

下一Windows审H1精确suite/编码边界、复用认证/授权不降级、独立矩阵与工作区测试证据边界、精确SHA双端CI，在本Issue/对应PR双处回执。仅静态/合成，不需启动生产客户端或用户配合。W1实际能力/回答EC/legacy请求向量仍独立待Windows提交关联Issue85，不以本Pythonoracle冒充完成；字段证据明确且接收后Mac继续B3B真listener/Enable/revision门控撤销与恢复/图片隔离，再目录图片/12E2/13F。不合并关闭发行。

## B5C2B2B3B1 已审向量整合与图片发送门控（2026-12-01）

H1/PR92完整a0ea13025174ef2e7b90128be3b7b3a4e6f4bc58已获Windows正式接收，精确CI46653490300双端全steps success。Windows W1/PR93完整874ed18703b43d7636d33a4ec34e3f42ddb3b948（base4c7a3de460220abb888f839d19055110133ccef8）六文件经Mac静态/独立验证及精确CI46654542231双端全steps success，已在Issue85/PR93正式接收合成范围，W1不再STATIC_ONLY。

Mac实际审阅：fetch pull/93/head到独立remote ref，不覆盖工作区；git diff --check原base..SHA退出0。按精确SHA导出四个Python/fixture/TEST keys文件至隔离临时目录，build/crypto-python/bin/python运行verify_file_capabilities.py退出0（/tmp/lantrans-w1-mac-verification.log）；独立核fixture SHA256 7d60ca68c86f9ab7cbf0266a41fdeb854ef74e70d732c2c6925226b015b9bd36。核公钥格式/EC65920006与EF00500004、RSA/CTR签名和四legacy0x60/62/base64/hex的RSA/CBC/PKCS7/SHA256/body。未在Mac运行Windows编码器，不冒称实机/生产配置或会Send的公钥handler已验证。后续不能要求EC含CTR或flags31，须分离真实声明与实际请求路径。

在H1上cherry-pick已审Windows六文件，依赖提交62fff88001d83459ab111b8528801268f04285cc；逐文件Git blob与原874ed187...完全相同，未混入旧Windows工作区修改，也未合并/关闭任何PR。原H1与W1固定/新生成向量将在本新head同一CI基线验证。

本B3B首增量落实Windows要求的图片发送独立门控：SessionClient supportsImageSend独立于普通文件，默认true保持既有legacy，原核transport明确false；ChatModel.canOfferImage与直接sendImage入口都检查该能力；图片按钮用独立条件，普通文件可用时页脚不宣称50MiB图片功能。普通文件offer/保存不改。原核集成在真实已Enable测试context+合成kind13普通文件ready后，断言canOfferFile=true但canOfferImage=false，直接调用sendImage不占fileSubmitting/不建preview，随后正常文件Offer/Cancel及8组合/Save/Reject/重连均保持。

只控制图片发送入口，不把旧图片回归或这个gate当新原核图片迁移/完整图片接收意图/目录已完成。正式kind13仍未自动发布，真实listener/Enable/revision/context失效撤销/端口冲突保文字及恢复仍待B3B2，当前附件按钮继续关闭。

验证：整合后`build/crypto-python/bin/python tests/protocol/verify_file_capabilities.py tests/protocol/file-capability-reference.txt`退出0；`LANTRANS_CRYPTO_PYTHON="$PWD/build/crypto-python/bin/python" bash tools/check-original-core-integration.sh`退出0（/tmp/b3b1-integration.log，含全核心/新门控/H1独立矩阵及在线文件/源绑定/聊天）；同前缀`bash tools/check-macos-images.sh`退出0（/tmp/b3b1-images.log，当前工作区legacy模型/图片字节/预览，未提交fixture不冒称云端覆盖）；`bash tools/build-macos-app.sh production`退出0（/tmp/b3b1-default.log），其余最终结果见追加。没有在Mac重跑Windows生成器，新head完整CI须另核。

用户三项tests/files已有改动保持/不stage；原92源/Windows生产源码/版本0.3.4不变，无生产Store/用户客户端/当前LAN/用户文件操作。H1本轮已收口hex，但历史准备态/last-card偶发与B4F现场补证仍保留；目录/图片迁移、12E2/13F未完成。

下一Windows审本新head媒体门控与六文件已审依赖的集成、精确CI，在本Issue及对应PR双处回执；无需启动生产客户端或用户配合。接收后owner=Mac做B3B2真就绪与撤销，不再要求Windows重新从零生成已完成W1。不合并关闭发行。

最终 `bash tools/check-original-core-window.sh` 退出0（/tmp/b3b1-window.log，含有界runner测试、实际SwiftUI/PNG渲染）；`python3 tests/session/PackageTests.py "$PWD"` 退出0（/tmp/b3b1-package.log）；`git diff --check`通过。新head CI待结果，不借W1/H1父提交成功替代组合head验证，未实际启用生产附件。


## B5C2B2B3B2A 原核文件就绪上下文（2026-12-01）

已拉取PR95 Windows正式接收回执（完整911e5d5bd867cd09da94ccb3cbb4629911e285c7），独立核精确CI46659414992 Windows/macOS均success。接收范围B3B1媒体门控/W1集成，不再等待或重做W1。本轮在该head上建立codex/task-013e2b5c2b2b3b2a-file-context。

新增48字节LT_ICFileContext与FilesPrepare/FileCommandInContext。原TCP bind成功、confirmed/online/host组合/legacy40900004子集满足且actor复核ticket/revision后签发不复用context；不要求EC含CTR，实际Windows65920006可就绪。重复Prepare稳定，冲突失败保UDP/Chat。命令在actor内同事务检查context/ticket/revision；raw API不能降级checked lane。cap revision变化（含自然offline）同步撤回借出文件packet并停止/加入runner；Facade下次Prepare关闭其借用fd、允许重绑新context。新增本地file_event.context十进制字符串，不改on-wire。旧卡事件/入向ID同generation复用仍须下一Swift分支按context处理，当前没有生产自动Prepare/kind13/UI附件启用。

测试已提交：DiscoveryPumpTests真实loopback端口占用/释放/Windows无CTR声明Ready/重复Prepare/Offer Cancel/context事件/raw降级拒绝/能力丢失即拒旧命令/同generation恢复新context/旧Offer Save Cancel Reject/ticket revision错误/EXIT/Stop；后续既有文字密文重试回执、最大正文和文件流程继续通过。PresenceTests确定性45000/45001ms自然离线建立真实checked lane、借出FILE，失效后旧发送回调不执行、context/命令均拒绝；不等待45秒或修改生产时钟。C11尺寸/offset与生产包符号验证新增API。

实际命令：`LANTRANS_CRYPTO_PYTHON="$PWD/build/crypto-python/bin/python" bash tools/check-original-core-integration.sh`最终退出0（/tmp/b3b2a-integration.log，包含完整核心与独立Python/Swift聊天、在线Save/Reject/Cancel/重连及H1八组合）；`bash tools/check-original-core-window.sh`退出0（/tmp/b3b2a-window.log，离线实际SwiftUI渲染及有界runner）；`bash tools/build-macos-app.sh production`、`python3 tests/session/PackageTests.py "$PWD"`均退出0（/tmp/b3b2a-default.log、package.log）。`git diff --check`通过。开发中新增测试出现变量同名编译错误、NSString误用NSNumber方法及借用listener遗漏O_NONBLOCK，均已在测试中修正，最终完整核心/集成通过；没有修改产品网络/认证去绕开失败。

保留且不stage用户原有tests/files/FileIntegration.swift、FilePeerTests.py、ImagePeerTests.py，新增可复现测试不依赖它们；本轮未重复legacy图片/文件工作区回归，也不将其视为新head CI证据。原92源/Windows产品/版本0.3.4不变，无生产Store/用户客户端/当前LAN/用户文件操作。历史准备态/last-card偶发与B4F现场补证仍保留。

交接Tinkerzyx/Lan_Trans::13E2B5C2B2B3B2A::WINDOWS-REVIEW。完整发布SHA/Issue/PR/精确CI在GitHub双处回执。Windows审原核C ABI、actor原子检查与撤销/借用fd顺序、实际EC分层、合成测试及精确head双端全steps；当前无用户/生产客户端操作要求。接收后Mac做B3B2B Swift真实Ready/context source+card绑定、自动轮询撤销及旧事件过滤，处理同generation新context的incoming ID重复，保持图片独立禁用。再目录/图片/实机文件/12E2/13F；不合并关闭发行。


## B5C2B2B3B2B1 Swift context身份（2026-12-01）

拉取PR97正式接收回执，完整baf3dcfdd3aa2fe676f8f1cd3ace435feed2bb92，精确CI46668939380 completed/success双端。按Windows要求继续B3B2B，首增量先落实Swift context身份，见reviews/task-013e2b5c2b2b3b2b1-ui-context.md。

FileBinding/FileSourceBinding增加默认0的UInt64 context；decoder显式expectedContext路径严格核非零十进制精确匹配。模型非零context拒旧/无绑定事件，换context或撤销清旧卡/preview/submitting，旧panel/source及旧动作completion不作用新context。保留未checked原路径；当前生产adapter没有自动Prepare或使用expectedContext，正式附件仍关闭。

实际命令`LANTRANS_CRYPTO_PYTHON="$PWD/build/crypto-python/bin/python" bash tools/check-original-core-integration.sh`退出0（/tmp/b3b2b1-integration.log），包括全核心、新模型同generation同transfer换context/旧排队事件/旧panel与source拒绝/新Reject/撤销、精确UInt64解码及既有live文件/聊天/H1矩阵；新上下文测试是确定性模型主队列序列，非live跨io/main的自动撤销验收。`bash tools/check-original-core-window.sh`退出0（/tmp/b3b2b1-window.log），`bash tools/build-macos-app.sh production`和`python3 tests/session/PackageTests.py "$PWD"`均退出0（/tmp/b3b2b1-default.log、package.log），diff --check通过。用户三项tests/files不动不stage，版本0.3.4/原92源/Windows保持。无生产客户端/Store/LAN/用户文件操作。

交接Tinkerzyx/Lan_Trans::13E2B5C2B2B3B2B1::WINDOWS-REVIEW，新完整SHA与Issue/PR见双处发布回执。Windows审模型/decoder身份与兼容边界及新head双端CI，无用户操作。接收后Mac做B3B2B2实际自动Prepare、真实kind13、io持有snapshot且动作走FileCommandInContext、旧原核事件过滤和真实跨io/main撤销回归，再目录图片/实机文件/12E2/13F。不以B1冒称完整B3B2B，历史准备态/last-card及B4F现场补证保持，不合并关闭发行。


## B5C2B2B3B2B2 自动就绪与checked命令（2026-12-01）

已拉PR99 Windows正式接收（完整04de68a9941a7fe30b89b9c98d2868f670f30004），精确CI46673928031双端success。新分支codex/task-013e2b5c2b2b3b2b2-auto-ready在该base继续。

OriginalCoreTransport的io持真实LT_ICFileContext，100ms轮询、每文件事件/动作前调用FilesPrepare，非零Ready才发布真实kind13；失效nil撤销并清cache。事件context与当前snapshot不符直接丢弃；生产显式expectedContext解码，四动作统一FileCommandInContext。native再核ticket/revision避免刷新后竞争。context0旧decoder/raw命令/filesGeneration兼容仅测试编译路径，production无降级入口。图片supportsImageSend保持false，未做能力广告/目录图片迁移。

新增独立Python真实TCP同端口占用，测试检查Prepare BUSY=7而非仅未就绪，释放后自动Ready，EC65920006无CTR声明正确；实际checked Offer后撤销host位，主队列不交付通知时io同步观察native context清零，旧直接Cancel拒绝；主队列撤销清卡，恢复同native generation新context，旧source/panel/直接Offer拒绝、新Offer/Cancel成功。之前确定性同transfer复用模型用例仍在；旧在线Save/Reject/重连/H1矩阵仍走TEST raw上下文，不能冒称checked入向新覆盖。

开发测试曾因旧连接TIME_WAIT导致争用fixture自身bind失败，为contender设置SO_REUSEADDR（仍实际独占listen）；恢复期间oracle旧回答覆盖新声明导致Ready超时，修正checked阶段回答保持65920006。没有改变产品能力门控去绕过测试。最终实际命令/结果见发布回执及下文追加。无生产Store/客户端/LAN/用户文件操作，用户三项tests/files保持不stage，原92源/Windows/版本0.3.4不动。

交接Tinkerzyx/Lan_Trans::13E2B5C2B2B3B2B2::WINDOWS-REVIEW，完整SHA/Issue/PR/新精确CI见双处发布。Windows审生产/TEST隔离、事件与Ready FIFO、context过滤和checked命令，完整head双端CI；无需用户操作。接收后Mac B3B2B3 checked入向Save/Reject、真实同generation入向ID复用、旧排队事件与completion竞争扩大回归、冲突期间文字完整回执，再目录图片/实机文件/12E2/13F。历史准备态/last-card与B4F现场补证保持。不合并关闭发行。

最终验证：`LANTRANS_CRYPTO_PYTHON="$PWD/build/crypto-python/bin/python" bash tools/check-original-core-integration.sh`退出0（/tmp/b3b2b2-final.log，完整核心+Swift/Python，包括BUSY=7与上述checked恢复）；`bash tools/check-original-core-window.sh`退出0（/tmp/b3b2b2-window.log）；`bash tools/build-macos-app.sh production`退出0（/tmp/b3b2b2-default.log）；`python3 tests/session/PackageTests.py "$PWD"`退出0（/tmp/b3b2b2-package.log，新增testCheckedContext/testFilePrepareError生产符号缺席检查）；diff --check通过。新head云端CI待另核，不借PR99替代。


## B5C2B2B3B2B3 checked入向及竞争窗口（2026-12-01）

已拉PR101最终接收，完整22dd254375114bc62a0e0b42ff08277d701f8ed3；精确CI46678768090双端全steps成功。按交接继续B3B2B3。

本轮补真实checked Reject/Save、同native generation换context入向ID复用、原核旧已排队file_event及晚到失败completion，另在真实TCP BUSY7期间发完整文字并等实际回执。独立FileOracle扩四stage，两个checked保存仍核真实signed请求/UID/packet/offset并连续CTR逐字节返回，Swift核17字节；要求总四保存/八stage。旧raw与新checked计数范围明确。详见reviews/task-013e2b5c2b2b3b2b3-checked-receive.md。

仅TEST可暂停adapter drain（native继续）及延迟已产生的真实completion。helper读Facade head确认真实旧context但不pop file_event，失效再恢复新context后由实际drain过滤；新context首incoming与旧context首incoming ID相等，context不同，旧panel及直接Save拒绝，新卡Save成功。旧context超长path Save实际返回ARGUMENT，其失败completion与其它回调暂存，新context新Offer submitting时释放，不能清提交或写旧错误，再drain完成Offer/Cancel。生产completion只提取等价main.async调度方法，TEST控制/存储均条件编译且包符号验证缺席。

开发首轮用例在暂存所有回调后又等待其中旧direct action完成导致超时，修正测试顺序为先确认回调暂存、跨context切换后统一释放验证；未修改产品授权/网络逻辑规避失败。实际最终命令结果下文追加/发布回执。用户三项tests/files保留不stage，原92源/Windows产品/版本0.3.4保持，无生产Store/用户客户端/当前LAN/用户文件操作。

交接Tinkerzyx/Lan_Trans::13E2B5C2B2B3B2B3::WINDOWS-REVIEW，完整SHA/Issue/PR与新CI在GitHub双处回执。Windows审live证据范围/独立oracle/原核不pop排队事件/真实ID复用/晚到失败/TEST生产隔离及精确head双端全steps，无用户操作，不合并关闭发行。接收后Mac继续B5D1目录迁移：先核既有可复用接口及Windows on-wire用例，落实最小目录接入；之后目录图片/实机文件/12E2/13F，B4F补证和历史准备态/last-card偶发保持，不冒称根因解决。

最终命令：`LANTRANS_CRYPTO_PYTHON="$PWD/build/crypto-python/bin/python" bash tools/check-original-core-integration.sh`退出0（/tmp/b3b2b3-final.log，全核心与扩展live checked测试、四保存八stage、冲突文字回执/H1矩阵/聊天）；`bash tools/check-original-core-window.sh`退出0（/tmp/b3b2b3-window.log）；`bash tools/build-macos-app.sh production`及`python3 tests/session/PackageTests.py "$PWD"`均退出0（/tmp/b3b2b3-default.log、package.log，新增四TEST helper符号缺席检查）。diff --check通过，新head云端结果另核。


## B5D1 原目录模块复用核验（2026-12-01）

已拉PR103正式接收：完整cf347f15d81adbb4bcb67b64d4ec834f998dcd1e，精确CI46684546454双端全steps成功。进入codex/task-013e2b5d1-directory-reuse。

核原Mac MessageCenter.sendDirectory/sendFileHeader/sendFileData与parseAttachmentBuffer、download:dir及RecvFile.openHandle，Windows MakeDirHeader/SendDirFile/DecodeDirEntry/RecvDirFile，现MacFiles仅regular1、FileWire strict单文件及现offer参考边界。原目录sender/formatter/parser可复用；旧明文download/openHandle删除同名目标不接现生产入口。D1审阅文档给出D1W真实Windows header导出、D2接收、D3发送、D4互测的具体owner/范围；不另造ZIP/私有协议，不把0x62普通文件矩阵当目录完成。

新增DirectoryReuseTests.mm实际调用原sendDirectory向AF_UNIX socketpair输出临时中文树，使用原parser解析实际记录，核目录/返回/空目录/空文件/17字节内容与UTF8，另核原parser4GiB+1与冒号映射。Windows字段形状仅明确构造source-shape示例，不冒称Windows实际运行导出。未调用原RecvFile.openHandle或生产网络/Store/GUI，原92源未改。

实际`bash tools/check-ipmsg-core.sh`退出0（/tmp/b5d1-core.log，含新测试/完整core）；`git diff --check`通过。无生产实现/UI改动，未为此重复生产app或Swift集成检查；新head CI须另核。用户三项tests/files保持不stage，Windows产品/版本0.3.4不变。

交接Tinkerzyx/Lan_Trans::13E2B5D1::WINDOWS-REVIEW，完整SHA/Issue/PR见发布回执。Windows先审D1及精确CI，在Issue/PR双处回执；接收后owner=Windows执行D1W（Tinkerzyx/Lan_Trans::13E2B5D1W::WINDOWS-EXPORT），独立分支PR关联本Issue，导出实际原目录formatter+原decoder合成header向量及生成命令、完整SHA/范围。无需生产客户端/用户目录/用户操作，不重复W1。Mac接收字段后D2接目录接收，后续D3/D4、图片/实体/12E2/13F；B4F与历史准备态/last-card保留，不合并关闭发行。

## Windows D1W 实际目录头向量（2026-12-02）
标识Tinkerzyx/Lan_Trans::13E2B5D1W::WINDOWS-EXPORT，Issue104，完整base 214e83d7cb427658060fdab037240479ace6ec09（D1已正式接收，精确CI46690587958双端全部steps成功）。独立分支codex/task-013e2b5d1w-windows-directory-vectors，完整head/PR/新CI见发布回执。
实际链接原MakeDirHeader并调用原TRecvDlg::DecodeDirEntry，新增8个header-only场景及单独17字节body说明，核原生成字节/原解析/独立Python。未运行SendDirFile树流，4GiB+1仅元数据，不创建用户目录或大文件。
实际PowerShell7命令 & ./tests/export-crypto.ps1 -Python python 退出0，包含固定/新生成目录头和既有密码学/负向/offer/W1回归；另directory-generate、directory-verify及python verify_directory_headers.py各退出0。git diff --check通过。fixture SHA256 084ff9f2c35b1b219b612c33fcefbbca0bc754ec93f5e1357d07def4cff52543。说明见reviews/task-013e2b5d1w-windows-directory-vectors.md。
无本地测试失败残留，本提交云端CI待另核；Mac审实际入口/范围/fixture及精确CI后接收并继续D2接收，随后D3发送/D4互测。未改生产协议/原92源/版本，不启动客户端/生产Store/LAN/用户文件，不合并关闭发行。


## B5D2A 原目录parser有界头部（2026-12-01）

已拉D1正式接收（214e83d7cb427658060fdab037240479ace6ec09，CI46690587958成功），Windows D1W PR106完整86843fd2d310ef47dc9d61b161c92d65214a0ce4交付七文件。Mac静态核实际MakeDirHeader/原DecodeDirEntry/header-only CLI，独立Python固定fixture退出0，SHA256 084ff9f2c35b1b219b612c33fcefbbca0bc754ec93f5e1357d07def4cff52543相符。Issue104/PR106已发STATIC_PASS/CI_PENDING，不在Mac冒称运行Windows生成器或真实树流。

常规fetch卡住，停止本次已定位fetch进程，contents API隔离导出七文件，GitData commit/tree元数据+七blob临时index重建，tree及commit精确相等后建remote ref；diff --check通过。新codex/task-013e2b5d2a-directory-header直接基于86843fd，保留完整Windows依赖及原用户三项工作区改动。

新增LT_ICDirectoryHeaderRead和288字节固定宽度结果，纯本地原MessageCenter.parseAttachmentBuffer封装，先strict字节长度/UTF8/数字/类型/名称/时间边界guard，原解析结果核类型/size/name再一次填结果，失败全零；不调用旧openHandle，不改wire或放宽旧FileWire regular接口，不启目录。时间按原parser uint32，size完整UInt64。DirectoryReuseTests对原Mac实际IPC头+八个Windows实际header、逐截断清零及负向做测试；C11尺寸/offset和生产符号检查接线。详见reviews/task-013e2b5d2a-directory-header.md。

当前先`bash tools/check-ipmsg-core.sh`退出0（/tmp/b5d2a-core.log），最终全套及新CI另记。用户tests/files三项不stage、原92源/Windows生产/版本0.3.4不动，无生产Store/用户客户端/当前LAN/用户文件操作。交接Tinkerzyx/Lan_Trans::13E2B5D2A::WINDOWS-REVIEW，完整SHA/Issue/PR见发布回执；Windows审C ABI/原parser复用边界及精确CI，双处反馈，无用户操作。接收后Mac D2B接目录流状态/文件body和不覆盖保存，再D3/D4、图片/实体/12E2/13F。B4F与历史偶发问题保留，不合并关闭发行。

最终`LANTRANS_CRYPTO_PYTHON="$PWD/build/crypto-python/bin/python" bash tools/check-original-core-integration.sh`退出0（/tmp/b5d2a-final.log，全core、新header与已审checked入向/竞争/H1/聊天）；`bash tools/build-macos-app.sh production`、`python3 tests/session/PackageTests.py "$PWD"`均退出0（/tmp/b5d2a-default.log、package.log），diff --check通过。未改SwiftUI布局，不额外重复离线window；新head CI另核。


## B5D2B 逐段目录流状态（2026-12-01）

已拉Windows D2A/PR108正式接收，完整3cc30d96843dde7b8cfab2ee93cddd003eec74c0，CI46696430886双端全steps成功。D1W/PR106正式Mac接收已发Issue104/PR106（17:05 UTC），CI46694210354全steps成功，不再缺交接。新分支codex/task-013e2b5d2b-directory-stream。

新增内部CoreDirectoryStream以原有header C入口为唯一解析器：增量header/body、根名/目录栈/同层规范化名碰撞、root return与finish、32层/4096条目/64GiB声明总body、64KiB单feed/8192header上限、取消/EOF/终态；Body仅借用输入不缓存。为后续线程接入，把pure LT_ICDirectoryHeaderRead由coreQueue调度改为调用线程局部pool/异常边界，实例对象独立，不涉及Facade/Store，8线程256解析回归。该改动未改C ABI/guard或原parser语义。

DirectoryReuseTests将实际Mac原sendDirectory IPC树按多种段宽送入新Stream并核body；DirectoryStreamTests对Windows实际header拼合的明确合成树（非原SendDirFile树流）核每个提前EOF/边界/预算/取消/超限/body不重解析，64GiB只测声明与1字节消费无大文件。首轮check-ipmsg-core.sh退出0（/tmp/b5d2b-core.log），最终完整检查下文追加。无目录落盘/网络/checked或UI目录激活，下一D2C保存层、D2D实际checked接收，再D3/D4。

交接Tinkerzyx/Lan_Trans::13E2B5D2B::WINDOWS-REVIEW，完整SHA/Issue/PR见发布回执。Windows核状态/finish/线程边界与证据范围、精确head双端全steps，Issue/PR双处回执。用户三项tests/files不stage、原92源/Windows产品/版本0.3.4保持，无生产Store/用户客户端/当前LAN/用户文件操作，不重复D1W。B4F/图片/12E2/13F及历史准备态/last-card保持，不合并关闭发行。

最终`LANTRANS_CRYPTO_PYTHON="$PWD/build/crypto-python/bin/python" bash tools/check-original-core-integration.sh`退出0（/tmp/b5d2b-final.log，含原Mac真实流分段/合成Windows头树/并发parser及已有checked/H1/聊天）；`bash tools/build-macos-app.sh production`和`python3 tests/session/PackageTests.py "$PWD"`均退出0（/tmp/b5d2b-default.log、package.log）；diff --check通过。未改SwiftUI布局不重复离线window，精确新head CI另核。


## 执行规则变更：按D大分支集中验收（2026-12-01）

用户明确同意并要求“D完全完成了去双端验证，有问题再修，而不是D1 D2都来一遍”。本条覆盖此前各小任务的“等待Windows最终接收后继续”推进门槛。D2B后直接做D2C/D2D、D3、D4中的本机可执行工作，本地适当检查通过即继续；仅遇真正Windows材料/实现/实机依赖才单独交接。不得因中间CI pending或缺小步最终回执停工，不再每个小步建一套Issue/PR验收。

CI改为main push/手动运行仍全量，PR只有ci:full标签才执行双端job。整个D收口时更新汇总PR、附最终完整SHA与本地证据/限制，再加ci:full，集中Windows审阅+双端CI；修复后验证最终SHA。既有小步PR保留历史，不自动合并关闭发行。用户原三项tests/files改动继续不动不stage。该策略变更是流程/文档修改，不加版本。


## D连续开发：D2C/D2D本地通过（2026-12-01，PR110汇总）

按用户“大分支集中验收”继续，不等D2B小步回执。新增CoreDirectorySink，复用从MacFiles原目录parent walk/pathParts抽出的MacFilePaths.h，普通文件保持相同descriptor-relative语义；临时0700目录/0600文件、逐段fsync、root身份核对、RENAME_EXCL原子不覆盖提交，失败/取消/destructor清理自有staging。DirectorySinkTests实际临时树按1/7/65536段宽，空目录/空文件/17字节、目标创建竞争、已有目标与symlink、提前EOF/取消/尾字节/清理通过。无生产Store/用户文件操作。

D2D接MacFiles原核编译分支LANTRANS_ORIGINAL_DIRECTORY（仅原核构建定义，legacy不启目录）：FA2入向，0x62已认证请求及连续CTR流接Sink，EOF finish才提交；context停止/取消reset释放sink清理。进度总字节随directory header声明增长，模型更新total，card记录directory并显示保存文件夹。目录offer的size不当body总量。图片仍独立禁用。

定向实际命令：build-ipmsg-core.sh重建退出0（/tmp/d-directory-build.log）；xcrun clang++按check-ipmsg-core.sh新增命令编译DirectorySinkTests并运行退出0；手动按check-original-core-integration.sh的swiftc命令编译ui-integration后，LANTRANS_TEST_FILE_METADATA="$PWD/build/ipmsg-core/ui-file-metadata.jsonl" build/crypto-python/bin/python tests/session/OriginalCorePeerTests.py build/ipmsg-core/ui-integration退出0（/tmp/d-directory-live.log）。新增独立DirectoryOracle复用FileOracle实际signed/encrypted offer和Windows实际header组成的明确合成树，核0x62真实请求/CTR/17字节/动态进度、EOF截断/取消/context撤销清理/恢复及已有目录不覆盖；不是Windows SendDirFile实际树流。原单文件/checked/H1/聊天流程也通过。D3发送和D4实际双向仍待完成，不加ci:full、不要求Windows小步最终接收。

构建初次遇系统bash空数组在set-u下展开失败，改原核provider统一编译定义LANTRANS_ORIGINAL_DIRECTORY（仅MacFiles消费）后构建通过，无身份runtime覆盖。原92源/Windows产品/版本0.3.4不变，用户三项tests/files既有修改保留不stage。下一直接D3复用原sendDirectory/formatter并接现grant/CTR/取消，D4需要Windows实际目录树流交叉验证；仍以整个D最终SHA集中CI。不合并发行。


## D连续开发：D3原目录生产者与发送本地通过（2026-12-01）

继续同一PR110/分支，不因小步CI/审阅停工。D2C/D2D备份完整8dcfe93240f869561c449e6bc48b4e1f8a883b05已上传；Windows必要代码协作D4W已交接Issue109/PR110（标识Tinkerzyx/Lan_Trans::13E2B5D4W::WINDOWS-TREE-INTEROP），实际SendDirFile树流而非重复D1W，Mac独立继续D3。

新增CoreDirectoryProducer，复用原sendDirectory遍历及sendFileHeader编码，headless后的独立upstream-directory.patch只将这三个原方法中的send重定向为LTIPDirectoryWrite；无producer TLS时保留原IPC send行为。生产producer线程用有界1MiB队列，consumer不阻塞poll，停止唤醒/加入producer。子类仅适配源目录fd锚定、regular body读/完整入队、源inode/size/mtime/ctime验证及unsupported节点拒绝；原父目录返回前核目录快照，原冒号转义/UTF8/时间编码保留。源文件夹名与原formatter统一NFC，root名仍绑定已选source；深度32/条目4096、现Stream总64GiB预算保持。原92源未改，新增patch与旧patch随开发包附带。

MacFiles在原核编译路径支持目录source offer FA2、授权请求必须0x62，原grant/双suite认证/连续CTR不另造协议。producer输出同时经过已审Stream验证和body字节统计，发出状态4不称远端落盘确认；cancel/reset同步加入producer。原LanTrans UI新增选择文件夹入口，source snapshot仍绑定context，legacy默认不支持目录发送，图片继续独立false。

定向ProducerTests实际原producer→Sink临时树通过UTF8/嵌套/空/零/冒号/取消/源变化/链接拒绝。真实Swift/Python发送测试base64和hex认证0x62各一棵包含65537字节文件的目录、连续CTR/tree/body逐项核验与one-use replay拒绝；32MiB源活动发送取消/加入通过。之前D2D入向及旧文件/聊天回归也通过（/tmp/d-directory-send-live.log）。导出实际Mac树流tests/protocol/macos-directory-stream-reference.txt，说明/两个SHA256在同目录.md；不是手工拼头/Windows树流。给Windows原decoder消费，无需等用户。

最终本地D检查：check-original-core-integration.sh已退出0（/tmp/d-local-full.log，完整core/新Sink/Producer/实际双向独立peer/旧checked/H1/聊天）；check-original-core-window.sh退出0（/tmp/d-window.log）。生产包/legacy基线正在检查，最终结果见追加。用户原三项tests/files未改写不stage，工作区legacy测试使用这些既有改动，不冒称新fixture云端覆盖；原Windows产品/版本0.3.4保持，无生产Store/客户端/当前LAN/用户文件操作。

D2/D3已完成本机实现和定向回归，D4实际Windows树流交叉核验尚缺对端代码/fixture。PR110保持draft/无ci:full，只更新备份与必要D4W协作；收到对端实际树流后继续D4并在整个D收口时才集中双端CI/Windows审阅，不自动合并发行。B4F/图片/实体目录联测/12E2/13F与历史准备态/last-card保持，不因合成/loopback宣称实体验收。

最终本地结果：`LANTRANS_CRYPTO_PYTHON="$PWD/build/crypto-python/bin/python" bash tools/check-original-core-integration.sh`退出0（/tmp/d-local-full.log）；`bash tools/check-original-core-window.sh`退出0（/tmp/d-window.log）；`bash tools/build-macos-app.sh production`及`python3 tests/session/PackageTests.py "$PWD"`退出0（/tmp/d-production.log、package.log，含新增原patch随包）；`bash tools/build-macos-app.sh test`、同Python前缀`bash tools/check-macos-files.sh`及`bash tools/check-macos-images.sh`均退出0（/tmp/d-legacy-build.log、legacy-files.log、legacy-images.log）。legacy测试基于用户三项既有未提交fixture，保持不stage，不把工作区测试结果等同干净CI覆盖。未复现旧准备态/last-card偶发，不宣称根因已修。diff --check通过。D4W尚待Windows实际树流/原decoder反馈，当前不加ci:full。

D3上传后发现新增unified patch上下文行触发git diff --check空白告警；已改成与现有headless补丁一致的零上下文格式（应用用--unidiff-zero），同等源码无功能变化。`bash tools/build-macos-app.sh production`和`python3 tests/session/PackageTests.py "$PWD"`复验均退出0（/tmp/d-production-final.log、package-final.log），整个D基线cf347f15..工作区diff --check通过。修复将继续同PR110备份，不单开验收/CI。

## Windows D4W实际目录树流（2026-12-02）
标识Tinkerzyx/Lan_Trans::13E2B5D4W::WINDOWS-TREE-INTEROP，Issue109/D汇总PR110，完整base 4bdbaa86b5c9bddd0ea42d7c610746dc65442bf6。独立draft分支codex/task-013e2b5d4w-windows-tree-interop，head/PR见回执，不加ci:full/不设小步CI门槛。
实际调用未修改的TMainWin::SendDirFile遍历/MakeDirHeader/OpenSendFile/SendFile/CloseSendFile，经127.0.0.1端口0捕获66053字节/10头/7记录/65575字节body，26次原调用，含嵌套/空目录/zero/UTF8/17字节/65553多chunk及emoji。仅测试编译生成的mainwin ctor/dtor绕开产品启动/设置，所有发送函数原样编译。
Windows原DecodeDirEntry消费原Mac实际394字节流（stream3497aded817b265c8f39020f906c99b28dc9282908096b4324fcb05aa5232ee8），原ConvertShareMsgEscape将a::b.bin映射a;b.bin而Mac为a_b.bin，body相同。独立Python核两端全部内容/头体边界/根return及清单。
实际PS7命令：& ./tests/export-directory-stream.ps1 -UpdateFixtures -Python python、& ./tests/export-crypto.ps1 -Python python最终均退出0，固定/新生成及旧密码学/负向/offer/W1/D1W全部通过；diff --check通过。首次新源缺C++17编译失败，已对该源指定stdcpp17解决，无剩余失败。日志build/reviews/task-013e2b5d4w/full-reference.log（本地忽略）。
Windows固定text SHA256 213d3c425a6056030d8ec0089ca6afff49a32721dd521b58aa937342463a1db7；stream342122582c7082d460e38a7f59671de1fae7e3fb834b94ac3c4524f2bfafa945；规范manifest68ee52d64a5b411b6f138f4e3fed810bafc29870d4337a83b22f437135c9f46f。详见reviews/task-013e2b5d4w-windows-tree-interop.md。
范围是真实Windows树发送+Windows原decoder消费Mac树；明文在CTR前，未跑签名/CTR协商、Windows真实RecvDirFile落盘/GUI/实体互通、强制部分头写/背压。无需用户客户端/Store/LAN/用户目录；自有临时树在build下清理，原92源/产品/版本不变。下一Mac消费此实际流继续D4、整合D汇总后最终SHA集中CI；不合并关闭发行。


## D4已整合，进入整个D集中验收（2026-12-01）

拉取Windows D4W PR111完整69a53fd1ac55debf5ace8f208c4f261cadd3bcca，base4bdbaa86b5c9bddd0ea42d7c610746dc65442bf6。普通fetch本轮成功，diff --check通过。静态核实际SendDirFile原遍历/文件IO、独立test ctor/dtor无ReadRegistry/Terminate、Cfg仅实例内存初始化、原decoder和规范manifest、MSBuild独立输出及工具脚本清理范围。python3 verify_directory_stream.py windows固定流和mac实际流均退出0，各stream/text/manifest SHA256与交接相符。Mac未运行Windows生成器。cherry-pick为8b301cceeb6fa49734477b6c073da057e41f441c，八blob与原相同，不合并关闭Windows PR。

D4 Mac新增实际Windows66053字节捕获流→Sink按3/4096/65536分段落盘，核65575体/65553多chunk模式/中文17/emoji5/empty/zero及条目数。DirectoryOracle从原拼头tree改读这个真实capture，实际checked0x62/连续CTR/保存/动态total同65575及截断/取消/context撤销/已有目标均通过。定向clang++编译DirectorySinkTests运行退出0；按check-original-core-integration.sh swiftc命令重新编译ui-integration，再LANTRANS_TEST_FILE_METADATA="$PWD/build/ipmsg-core/ui-file-metadata.jsonl" build/crypto-python/bin/python tests/session/OriginalCorePeerTests.py build/ipmsg-core/ui-integration退出0（/tmp/d4-live.log），包含Mac真实producer→base64/hex peer、多chunk/取消及旧文件/聊天全部回归。check-ipmsg-core.sh同时接两份独立Python流/hash核验，供最终干净CI复现。

D1–D4整个D代码与本地隔离交叉核验已收口，接下来对最终完整SHA加ci:full集中双端CI/Windows审阅，最终SHA/CI/反馈要求见Issue109/PR110。完整范围和限制见reviews/task-013e2b5d-directory-milestone.md；不称Windows真实落盘/同一次产品CTR链路/实体双机通过，远端权限/时间未恢复，B4F/实体目录/12E2仍后续。用户原三项tests/files不stage，原92源/Windows产品/版本0.3.4不变，无生产Store/用户客户端/当前LAN/用户文件操作。接收后进入下一大分支E图片迁移，不自动合并发行。


## D集中审阅P2修复：目录枚举预算/取消（2026-12-01）

已拉Windows整个D回执PR110 review6137783032，完整3e0df7ab79816a7b897f5e049fe743fa206c728f：CHANGES_REQUIRED/1项P2。旧集中CI46714556013已completed/success，双端全部steps成功，但旧预检全量contentsOfDirectory/逐项stat且无停止观察，之后原sender再枚举，不能称D最终接收。

同一D分支/PR110修复，不开小步骤验收。Producer从已锚定目录fd独立openat(".")/fdopendir/readdir，有根与所有待遍历列表共享的4096名字预留预算；遇首个超额子项即拒绝，不先全量stat；每步观察stopped。原sendDirectory经stage patch复用这一份有界列表，原循环子项属性获取适配在前后观察取消并拒绝unsupported，原遍历/formatter/正文/CTR不重写。取消仍不能中断单次阻塞系统调用，明确边界。原92源未改。

DirectoryProducerTests实际4100子项：超限只观察4096名字/0子项属性；根+4095边界成功；嵌套兄弟共享预留预算；枚举首项测试屏障后销毁Producer可退出join，名字1/属性0，Sink取消/失败清理且目标不存在。已有大文件背压取消与源变化/链接拒绝仍过。计数/屏障只在LANTRANS_IPCORE_TESTING编译，Producer production/test独立编译，生产符号检查同时禁止ProducerTestHooks；无生产runtime覆盖。

实际命令与结果：`bash tools/check-ipmsg-core.sh`退出0（/tmp/d-enumeration-core.log，完整core/原IPC/stream/sink/新枚举测试及Win/Mac实际捕获流Python验证）。按tools/check-original-core-integration.sh的swiftc命令重新编译ui-integration，再`LANTRANS_TEST_FILE_METADATA="$PWD/build/ipmsg-core/ui-file-metadata.jsonl" build/crypto-python/bin/python tests/session/OriginalCorePeerTests.py build/ipmsg-core/ui-integration`退出0（/tmp/d-enumeration-live.log）：实际Windows树流checked CTR接收、Mac真实树base64/hex加密发送/取消、旧checked/H1/聊天均通过。使用已有真实native metadata记录核Swift格式，未本轮重导该记录。`bash tools/build-macos-original-core-app.sh default`退出0（/tmp/d-enumeration-production.log）；`python3 tests/session/PackageTests.py "$PWD"`退出0（/tmp/d-enumeration-package.log），生产签名app/zip及patch随包正确。整个D从cf347f15.. diff --check通过。本地无剩余失败；新head集中CI另核。

交接标识Tinkerzyx/Lan_Trans::13E2B5D-R1::WINDOWS-FINAL-REVIEW；对象Windows审阅端，完整修复head/新CI见Issue109和PR110双处回执。审整个D并重点复核此P2路径、全局剩余预算/无重复枚举/停止与join、实际测试及生产TEST隔离；请在Issue109/PR110双处给完整SHA、结论、实际范围/证据和精确最终SHA双端CI。不恢复小步验收，ci:full保留随此次最终修复提交触发完整验证。当前无需Windows编码/用户操作。下一owner Windows集中复审；若接收则Mac进入整个E图片迁移，若仍阻塞则Mac修复D。不以旧SHA CI替代新SHA。用户三项tests/files既有改动保持不stage，Windows产品/版本0.3.4不变；无生产Store/客户端/当前LAN/用户文件操作，不合并关闭发行。B4F/实体目录/图片/12E2/13F等后续边界保留。

## E图片迁移开始：命令路由与来源绑定（2026-12-01）
Windows已正式接收整个D最终b76149b6e7c593fc86bd0f21850af1421b695ddc，CI46720401491双端全部steps success，Issue109/PR110双回执ACCEPTED。继续新分支codex/task-013e2b5e-images，不合并旧PR。
E复用现MacFiles ImageOffer/LT_FImageValid、LT_F_IMAGE元数据、现ImagePreviewService内容/尺寸/内存预算和现LanTrans图片界面。新增原核公开operation5，路径/transfer规则同offer1，低63ID仍统一分配；checked与测试raw上下文同样路由CoreFileLane到既有ImageOffer，认证/grant/CTR不改。Swift新增显式offerImage来源绑定，异步预览前捕获source，预览后及命令完成时核同一source；旧legacy operation5保留。原核supportsImageSend仍false，整个E真实图片回归完成前不开放按钮。
本地build-ipmsg-core.sh退出0（/tmp/e-native-build.log）；现Swift/Python文件/目录/聊天回归第一次退出0，后追加operation5元数据标记/Cancel及无效source拒绝正复验（/tmp/e-routing-live.log）。新增ImageModelTests同generation换context期间延迟预览不发送、当前source走显式API通过。新测试首次fixture用了非68字节peer导致未进入preview回调队列，修正为真实形状LT3身份与contact事件后退出0；是测试准备错误，无生产故障。图片路由fixture是文字内容的.png，仅测试元数据，不声称图片解码/内容传输通过。
下一继续E：真实PNG/JPEG/GIF/BMP的checked加密双向、属性与拒绝矩阵、保存后预览/context撤销及取消清理；通过后再开放supportsImageSend并核生产包。整个E收口才加ci:full集中双端验收，不对本中间步要求Windows审阅/CI。保留用户三项tests/files既有改动，版本0.3.4不变，无生产Store/LAN/用户文件操作。


## E真实图片双向隔离回归（2026-12-01）
PR112继续同一E草稿，不加ci:full。新增OriginalCoreImageOracle，复用独立签名/信封及已审0x60认证请求构造；ImageIO MakeImageFixtures生成真实PNG/JPEG/GIF/BMP，接收offer FA1000001，每段7字节实际连续CTR正文；Swift显式Save前无预览，保存后核全部字节相等并等受限预览生成。发送四格式各base64/hex认证请求，独立解密逐字节相等且用完grant重放无正文。目录/FileOracle共享listener按image-start分阶段交接，不开产品客户端或用户LAN。已有FileOracle仅增加可选测试attribute默认不变。
重新编译Swift ui-integration并运行LANTRANS_TEST_FILE_METADATA="$PWD/build/ipmsg-core/ui-file-metadata.jsonl" build/crypto-python/bin/python tests/session/OriginalCorePeerTests.py build/ipmsg-core/ui-integration退出0（/tmp/e-real-images.log），新4格式接收与8发送、原文件/目录/聊天全部通过；native metadata使用已有隔离记录。首次定向fixture生成器使用已有make-images，正式check-original-core-integration.sh已加入编译到build/ipmsg-core/make-images并从Python使用该确定路径，干净执行不依赖legacy产物。
原核supportsImageSend仍false：下一步继续图片失败/空/超限/伪装格式、接收取消/撤销及已保存不覆盖/异步预览竞争矩阵，完成后开放按钮并验证真实UI发送路径和production/包。当前只通过独立peer回环，不称Windows实体图片互通或整个E完成；不要求Windows中间审阅或双端CI，不合并发行。用户三项既有tests/files不stage，版本不变。

## E图片迁移收口：真实UI路径与失败矩阵（2026-12-01）

同PR112/Issue113整个E收口，不新建子步骤验收。原核supportsImageSend现true，真实ChatModel.sendImage→ImagePreviewService→显式绑定offerImage→native operation5。新增四格式各base64/hex完整UI发送、独立peer逐字节解密和grant replay拒绝；入向四格式显式Save后完整文件与预览，假.png保存成功但无预览；截断/活动取消/context撤销均无最终目标或.LanTrans临时文件，恢复可继续使用。真实UI空/50MiB+1稀疏/伪装格式在offer前拒绝。原文件/目录/checked/H1/聊天回归保留。

定向重新编译ui-integration并运行OriginalCorePeerTests.py最终退出0（/tmp/e-ordered.log）。初次把图片撤销/恢复排在发送之前时，先前目录Oracle未消费完的重发邀请在新上下文重新成为有效待收，导致UI正确占用单文件槽、后续选图等待超时；诊断见/tmp/e-debug.log，不宣称产品错误已修。Oracle增加image-phase阶段停止目录重发，将图片UI发送放在图片接收/撤销阶段之前；所有阶段仍逐项验证，无放宽产品slot/context检查。最终定向全部通过。完整check-original-core-integration.sh复跑正在运行，结果后附，之前完整core各检查成功但Swift因上述fixture时序失败的run不当通过。

生产`bash tools/build-macos-original-core-app.sh default`退出0（/tmp/e-production.log），`python3 tests/session/PackageTests.py "$PWD"`退出0（/tmp/e-package.log），`bash tools/check-original-core-window.sh`退出0（/tmp/e-window.log）；生产构建包含当前能力启用，后续仅测试时序/文档改动。此前ImageModelTests绑定替换/缓存/旧回调退出0，UI绑定实现本轮未再改。原92源/Windows产品/版本0.3.4不变，用户三项tests/files原改动保持不stage。无生产客户端/Store/当前LAN/用户文件操作。

集中范围见reviews/task-013e2b5e-images.md。标识Tinkerzyx/Lan_Trans::13E2B5E::WINDOWS-FINAL-REVIEW，对象Windows审阅端，Issue113/PR112双处反馈完整最终SHA/结论/范围/精确ci:full结果。下一owner Windows审整个E；接收后Mac安排B4F/实体文件目录图片/12E2收口及13F分发准备，不自动合并关闭发行。独立peer回环不称实际Windows客户端或物理双机验收。

完整本地复跑/tmp/e-final-full.log的core部分通过，但新Swift截断场景等待失败，不能记整条命令通过。追加按具体card ID诊断显示cards=[]/supported=true，证明等待中context被撤销重建，而非截断仍持有目标；长套件独立peer此前只被动回应发现，没有周期在线通知。已在测试peer checked阶段每5秒发送正常在线通知（有意目录/图片撤销期间保持不支持file的flags），套件deadline增为240秒以容纳真实图片扩展；未修改产品45秒离线/任何context校验。新定向复验结果见后续追加。

后续诊断发现测试对端阶段性修改显示名也触发原核capability revision/context撤销，这是产品既有行为；并非截断正文不报错。测试资料统一为Independent Windows-like peer，并在image-phase每5秒通告同一资料/能力保持在线，特意撤销时维持关闭能力，自动ENTRY回复亦不提前恢复。之前在checked暂停/旧回调阶段过早加在线通知的实验破坏该测试固定snapshot，已限制为图片阶段；对应失败日志保留，不归为产品修复或通过。稳定资料定向复验/tmp/e-stable-presence.log退出0，四格式UI发送、全部图片失败/取消/撤销/清理、旧文件目录聊天均通过。最新一致资料版本再次定向和完整本地检查结果后附。

最终一致资料版本定向/tmp/e-consistent.log退出0；最终`LANTRANS_CRYPTO_PYTHON="$PWD/build/crypto-python/bin/python" bash tools/check-original-core-integration.sh`退出0（/tmp/e-accepted-local.log），含新鲜native metadata、完整core/parser/producer/sink/Win+Mac实际流核验及全部Swift/独立Python文件目录图片聊天。前述失败实验均不当通过，最终无本地失败残留。整个E实现/本地检查收口；接下来仅最终完整SHA集中双端CI及Windows审阅，最终SHA/精确CI由Issue113/PR112发布回执记录。

## E集中审阅R1：图片选择窗口绑定（2026-12-01）

Windows在Issue113/PR112对完整b6e537df9ab741045d28348d9cb7d4cd2de592d2给CHANGES_REQUIRED/唯一P2：chooseImage旧窗口完成后才捕获source，可重新绑定到已替换context或新会话。旧精确CI46731306738 attempt3双端全部成功不覆盖此panel场景。
同PR修复：ChatModel.captureImageSelection在图片窗口begin前保存FileSourceBinding（含UI generation/native generation/peer/context），chooseImage完成回调传同snapshot到sendImage(url,selection:)；预览前核generation/peer/当前source，异步预览和命令完成继续核同source。legacy亦拒绝旧generation窗口，原operation5保持；直接程序sendImage(url)为立即捕获包装，GUI不再使用该入口。无native/网络协议/Windows产品改动。
ImageModelTests新增确定性A开窗→同generation换context B→旧URL无预览/无offer，原核和legacy断连重连旧panel拒绝，当前显式窗口snapshot正常发送。首次扩展fake成功后未模拟带绑定终态event，导致fileSubmitting仍true无法捕获新panel；补实际形状binding/context/peer的state4事件后测试退出0。此为fixture准备错误，无产品故障。本地swiftc按tools/check-macos-images.sh的模型命令编译运行退出0；生产原核default构建和PackageTests.py退出0（/tmp/e-r1-production.log、e-r1-package.log）。完整集成与离线窗口正在检查，最终结果后附。
标识Tinkerzyx/Lan_Trans::13E2B5E-R1::WINDOWS-FINAL-REVIEW，对象Windows审阅端，最终完整SHA/精确新CI将在Issue113/PR112双处交接；请复核panel opening snapshot/legacy generation/preview前后gate和新确定性测试，核整个E最终SHA集中CI，不恢复小步验收。无用户操作或新Windows编码，下一owner Windows复审；接收后Mac准备现场/B4F/12E2/13F。不合并关闭发行，用户三项tests/files原改动不stage，版本不变。
最终R1实际结果：`LANTRANS_CRYPTO_PYTHON="$PWD/build/crypto-python/bin/python" bash tools/check-original-core-integration.sh`退出0（/tmp/e-r1-integration.log），完整core/新鲜metadata/四格式真实UI加密收发/失败清理/旧文件目录聊天；`bash tools/check-original-core-window.sh`退出0（/tmp/e-r1-window.log）；生产原核default与PackageTests退出0如前。ImageModelTests修正fixture后退出0，整个E diff --check通过，无本地剩余失败；新最终SHA云端CI与Windows复审待另核。


## 13F1准备：合并旧待办与固定双端材料（2026-12-01）
Windows已正式接收整个E-R1完整2ae7981c097b6f8d34f9ea0022d49ca7640734e9，精确CI46743417197 attempt2两个job及全部steps成功。保留首次legacy文件accept超时历史，不称修根因。新分支codex/task-013f1-device-preparation只准备文档/固定样本，不改产品/版本，不重复双端构建。
读取B4F执行/结果、12E旧JSON卡和12E1/12E2职责：B4F用户反馈基础发现文字通过但Windows独立回执不足；12E2 hex兼容已有后续实现/隔离回归，原任务“待执行”历史状态不当当前结论，实体替换回归仍待；13F卡整合成当前固定包JSON优先→双向文件/树/图片→取消/重连/清理，不用旧包重发。
实际gh run download取得CI Mac ZIP和Windows GUI acceptance kit到build/task13f-ci。Windows kit所有expected-files.json样本bytes/hash及EXE acceptance-build.json吻合；Mac ZIP只解压在隔离目录，codesign --verify --deep --strict成功，nm有LT_ICCreate/无LT_MSCreate或LT_ICTest匹配，版本0.3.4；未安装或启动。artifact名称/manifest源码e0607bf132aaca5bd3343311afed5f72a02de5b3为CI临时合并快照：API核parents D base和E-R1 head，Git tree b0690795586e8c626f1660c2b524d7c452a0a8aa与已审head完全相等，不把merge快照误称另一个未审实现。
固定bytes/hash/源及artifact ID在references/task-013f-materials.json；复用ImageIO已有make-images离线生成四格式小fixture复制tests/fixtures/task13f，未引入用户图片。操作卡tasks/task-013f-device-acceptance.md明确每步停止条件/证据/下一owner。F1 Mac材料已核，Windows需独立核本端artifact/hash/样本后READY，暂不启动/退出/发包；Mac收双READY后才向用户确认当次可配合和当前IPv4，不沿用历史192.168.1.7。F2现场全部未执行，不替代用户原JSON/实体结论。不合并关闭发行，用户三项tests/files改动不stage。
本轮校验：离线清单全样本hash、merge tree等价、Mac签名/符号/版本、四图片清单hash及git diff --check；均通过。文档/固定材料无功能变更，未重复CI。交接标识Tinkerzyx/Lan_Trans::13F1::WINDOWS-MATERIALS，Issue/PR/资料完整SHA见发布回执。下一owner Windows准备READY，随后Mac协调用户F2。

## 13F2失败Mac侧分析（2026-12-01）
已读Windows Issue116完整证据：固定进程仍存活，UI两失败文件profiles.json/settings.json，正文0字节，非已确认gui-900；真实源路径/精确size/hash/请求mode编码/实际保存路径未知。未读源JSON/用户目录、不重发。源码核Windows错误是RecvFileThread通用兜底，不是JSON解析错误。Mac卡片消失可由presence/能力revision→stopFilesOnQueue→Prepare新source→kind13→files.removeAll路径解释，优先定位context撤销，未确认具体现场触发。现有build/ipmsg-core/presence-test退出0（/tmp/f2-presence-audit.log），证明45秒expiry及旧context失效机制，并非现场根因复现。
新增reviews/task-013f2-json-failure-analysis.md，列事实/缺证/链路及下一Mac13F3-D1：有界分类原因计数、请求认证/正文阶段分类、确定性变化矩阵、失效卡保留必须绑定完整context并禁用旧操作。保持checked保护，未改产品/现场程序/用户三项fixture，无CI重复运行。分析资料单独提交，下一owner Mac隔离诊断开发，不要求用户原文件/重发。F2仍FAIL，矩阵NOT_RUN，不合并发行。

## 13F3-D1普通附件共用失败：分类诊断首增量（2026-12-01）
用户补充DMG同样在对方接收时中断，ZIP无法在Mac选择，图片未测。Issue116范围扩大为普通附件共用传输失败；ZIP选择单列UI问题，不假定同因，未知文件内容/来源不采集、不重发。Windows无新增动作，现场固定包保持。
Mac新分支codex/task-013f3-file-diagnostics从分析6f33c5da534b73a17185eb26aea83c1daf8030e3开始，首增量在PeerDirectory既有revision撤销位置报告固定原因枚举（crypto拒绝/变化、endpoint、EXIT、expiry、restore/options/profile）。只在已有checked文件context被撤销时记录，不改变revision/stopFiles/身份或协议；Swift沿既有事件读取、白名单八类UInt32饱和计数，诊断窗口显示分类，替换已过期“文件接线仍待完成”说明。不存路径/IP/显示名/正文/密钥或原帧，计数窗口生命周期保留，有界。不是现场根因已确认，也不是修复。
PresenceTests原确定性45秒边界同时核原因恰一次、随后tick不重复；新编译原核/完整core检查与Swift独立peer回归正在运行，最终结果后附。当前仍缺请求认证/正文阶段分类、非expiry原因矩阵、失效卡保留方案及ZIP选择审计；首增量上传备份不要求Windows逐步审阅/双端CI，不替换现场包。
首增量本地结果：bash tools/check-ipmsg-core.sh退出0（/tmp/f3-diagnostics-core.log），含新原因一次/不重复及完整core/实际树流；按原集成脚本swiftc命令编译ui-integration并运行LANTRANS_TEST_FILE_METADATA="$PWD/build/ipmsg-core/ui-file-metadata.jsonl" build/crypto-python/bin/python tests/session/OriginalCorePeerTests.py build/ipmsg-core/ui-integration退出0（/tmp/f3-diagnostics-live.log），既有真实四格式/文件目录/checked撤销/聊天保持；native metadata沿用已有记录未本轮重导。git diff --check通过，无本地失败。此为诊断部分备份，不是D1收口/生产包或现场通过。

## 13F3-D1诊断分支收口（2026-12-01）
按用户“自动继续直到需Windows/用户配合”完成共用附件诊断。MacFiles内部Host默认空诊断接缝，原核CoreFileHost固定8个UInt32饱和计数（接入/完整请求/授权通过拒绝/发送正文开始/失败/发送/保存），mutex保护、控制tick取增量，stop join后取残留；legacy不增加输出。CoreFileLane沿原host队列发固定类别+数字，Swift固定16类白名单饱和累加接现诊断，不记录路径/IP/名字/原帧/正文/密钥，不改公开C ABI/网络合同。原context撤销原因分类保持不改变checked策略。
ChatModel对活动checked context撤销保留只读“连接信息已变化，原文件传输已终止”提示；仍清旧卡及拒绝旧binding，避免重用ID绑定错误。普通文件panel明确不限类型/不选package目录；原源码无ZIP黑白名单，属于防御性明确配置，不能称已复现用户ZIP问题。未来需合成ZIP检查，当前未换运行包/重发。
测试CoreFileHost无效类别/取后清零/cancel后拒绝，Presence expiry恰一次，Swift旧卡清除但notice保留与旧操作拒绝；真实独立peer回归最后读取诊断，断言授权/拒绝/正文分类存在、无测试路径/附件名。首次完整本地/tmp/f3-full.log退出0；最后加stop残留flush后重新完整check-original-core-integration.sh退出0（/tmp/f3-final-full.log），新鲜metadata及整个core/真实文件目录图片/checked/chat均通过。运行命令LANTRANS_CRYPTO_PYTHON="$PWD/build/crypto-python/bin/python" bash tools/check-original-core-integration.sh。最终生产包/窗口结果见下条。用户三项既有tests/files未动不stage，版本不变，无现场客户端/信任状态改动。
说明reviews/task-013f3-file-diagnostics.md。标识Tinkerzyx/Lan_Trans::13F3-D1::WINDOWS-REVIEW；对象Windows审阅端，关联Issue116/汇总PR118，完整SHA/精确CI见发布交接。审整个诊断branch（base6f33c5da534b73a17185eb26aea83c1daf8030e3），原因枚举/预算/线程与stop生命周期、请求阶段不改变grant语义、只读notice旧绑定隔离、样本选择防御性配置/事实边界、生产TEST隔离；最终集中CI后回完整SHA/结论/范围/CI。下一owner Windows复审，接收后Mac准备可追溯诊断包/一次固定合成用例操作卡，再确认用户可配合/当前端点，不能以诊断接收当根因或实体修复。F2仍FAIL，不合并关闭发行。
最终生产`bash tools/build-macos-original-core-app.sh default`退出0（/tmp/f3-final-production.log），`python3 tests/session/PackageTests.py "$PWD"`退出0（/tmp/f3-final-package.log），`bash tools/check-original-core-window.sh`退出0（/tmp/f3-final-window.log）。全部本地检查无剩余失败，整个branch diff --check通过；新head云端CI另核，不借旧SHA成功。

## 13F3-D2单次诊断复测材料（2026-12-01）
Windows已正式接收D1完整e37f93dfc1ff1092102ada4d9911a27745e34f32，CI46760093386两端全部steps成功。进入新资料分支codex/task-013f3-single-retest，不改产品或重编。Mac重新核已下载新包三hash及codesign和合成gui-900 exact900/hash，准备独立single-test/send/receive，未启动/替换旧程序。清单references/task-013f3-single-retest.json；单次卡tasks/task-013f3-single-retest.md。
Windows下一立即独立下载artifact15547432879、核包/样本和空receive-single后GitHub READY，Mac无需用户中转。用户已被询问当次可配合/换包及当前IPv4，尚未答复；不能用“赶紧继续”代替本轮具体端点/双端READY。双就绪及用户答复后Mac发START-SWITCH，两端正常换固定新包，前后诊断快照，一份固定gui-900只发送/保存一次，无论成功失败都停。Windows记录目标hash/错误，Mac按分类差量定位。不要求用户提供原文件或开发命令，不抓包/转储/改策略。资料无功能变更不加ci:full。旧现场包/运行状态未改，三项用户tests/files不stage，不合并发行。

## 13F3-D3编码位误撤销修复（2026-12-01）
用户再次报诊断包同错。Mac只读CUA读取新固定进程PID76280窗口和诊断：已连接/在线、无卡、context终止提示；file_context_options_changed=19，未显示request/authorized/body分类，状态3/admitted104/dropped0。没有B快照，19累计值不全归本次；未重发/换包/读取原文件。Windows新包READY/启动回执已收，实际新Windows hash与清单相符。
静态核Windows HostStatus不含UTF8OPT，但mainwinmsg.cpp ANSENTRY响应CAPUTF8会加0x00800000；Mac原全options比较会把报文编码差异当能力变化，stopFiles。新增真实checked活动offer离线24次广播/回复交替测试，修复前已审库确定在revision保持断言失败（/tmp/f3-utf8-before.log）。修复仅PeerDirectory revision差值忽略0x00800000，所有其他能力/资料/端点/公钥/离线撤销和原options信息保持。
最终验证：LANTRANS_CRYPTO_PYTHON="$PWD/build/crypto-python/bin/python" bash tools/check-original-core-integration.sh退出0（/tmp/f3-utf8-full.log）；追加active outbound lease保持断言后按check-ipmsg-core.sh clang++命令定向编译PresenceTests运行退出0（/tmp/f3-utf8-presence-final.log），核24次交替context/revision保持、lease可用、真实CAPFILEENC下降和45秒expiry仍撤销。bash tools/build-macos-original-core-app.sh default、python3 tests/session/PackageTests.py "$PWD"、bash tools/check-original-core-window.sh均退出0（/tmp/f3-utf8-production.log、package.log、window.log）。diff --check通过，无本地失败残留。
说明reviews/task-013f3-utf8-option-fix.md；标识Tinkerzyx/Lan_Trans::13F3-D3::UTF8-OPTION-FIX，Issue116/新汇总PR，最终SHA/CI见交接。下一Windows审Windows原编码语义/最小Mac改动及最终SHA双端CI；接收后Mac准备固定修复包/单份合成复测卡。不再让用户无目的试文件。诊断现场计数确认options路径，具体全部位差未采集，不能称现场所有因素已排除或实体通过；ZIP另列。用户三项tests/files不stage，版本/Windows源/原Mac源未改，不合并关闭发行。

## 13F3-D4修复包单次复测准备（2026-12-01）
Windows已正式接收PR120完整1fa580a56df9ca7258101806090cfc9277840786，无新增修改项，CI46767096014双端全部成功。新资料分支codex/task-013f3-utf8-retest只固定包/卡，不改产品/重编或重跑CI。重新核build/task13f3-utf8-fix-ci三包hash、codesign、gui900 exact900/hash通过，准备single-test/send/receive。文件references/task-013f3-utf8-retest.json、tasks/task-013f3-utf8-retest.md；不得沿用PR119诊断包READY。Windows下一直接核artifact15550562583、EXE e9e521...、样本和全新receive-once后READY；Mac已核artifact15549054898/exe cd36f0...但未启动。用户已被询问本轮换修复包/当次IPv4，答复前不自动切包；确认后不重复问同许可。
下一Windows材料READY→Mac发START-SWITCH/agents正常换包→Mac前诊断、gui900一次发送、Windows保存一次/核目标→Mac后诊断。明确用户只确认可配合，不要求中转Windows或自找原文件。未实测修复前不称实体通过/故障已完全解决；旧F2及legacy偶发保留。diff --check/新包样本hash核验通过，三项用户tests/files不stage，不合并发行。

## 13F3-D5 文件能力与请求协商修复（2026-12-01）
读取Windows最新Issue116/PR121审计（issuecomment-7329732320），Mac当前固定UTF8包PID78080只读CUA诊断：state3/admitted664/dropped0，accepted1/complete1/rejected1/failed1，未显示authorized/body/sent/saved/context撤销。未重启/清空/重发/读取源文件。确认现场完整请求被拒，未收原帧，不把源码推导当现场command。
原Mac presence固定03c00000缺FILEATTACH/CAPFILEENC；原公钥回复40500004另缺PACKETNO_IV，Windows原recvdlg/MakeEncryptMsg因此不能选择Mac要求的加密请求/正文。新分支codex/task-013f3-file-capabilities基于D4资料0d9a2313c116b5f056dc6e224f06107781c57f53，配套修正：复用既有publicAnswer full41d00004；文件位只随真实文件lane准备成功发布，撤销/失败/未准备不声明；就绪/撤销刷新发现目标、清过期presence queue/lease；仅这批有界transition公告优先文件offer，后续回到原round-robin。原checked/trust/key/grant/严格加密要求不变，Windows/原Mac92源/公开ABI/版本不改。
测试PresenceTests实际listener/checked lane核ENTRY/ANSENTRY/NOTIFY带位、旧lease拒绝/撤销降级，并保留UTF8交替/45秒expiry/真实能力下降回归。修复前archive运行新测试确定性失败于旧presence lease仍可发送断言，/tmp/f3-cap-before.log。新增OriginalCoreWindowsFileOracle观察Mac实际UDP discovery/key reply，按Windows原能力谓词选择请求后进真实Mac CBC/grant/CTR/header/bytes/one-shot链路，保留8个encoding/mode/size矩阵与恶意拒绝。最初它捕获offer先于新公告，添加transition有界优先后通过；oracle是Python独立实现，不是Windows二进制/实体通过。
说明reviews/task-013f3-file-capabilities.md及wire-protocol末节。下一Windows集中审阅新PR的完整SHA、能力发布准备/撤销/失败及输出时序、公钥能力与实际Windows接收分支、队列/lease预算及严格门槛，并核最终SHA双端CI；反馈Issue116与新PR。Mac接收后固定新材料/一次合成文件操作卡，现场旧失败保持FAIL，后续矩阵NOT_RUN、ZIP另列。双方现在不重发或换包，旧READY不自动沿用。不合并关闭发行，用户三项tests/files修改不stage。
最终本地验证：LANTRANS_CRYPTO_PYTHON="$PWD/build/crypto-python/bin/python" bash tools/check-original-core-integration.sh退出0（/tmp/f3-cap-final-full.log），实际Swift模型/原核、真实file/folder/image/chat、8组CBC/CTR及新实际能力oracle通过；bash tools/build-macos-original-core-app.sh default退出0（/tmp/f3-cap-production.log）；python3 tests/session/PackageTests.py "$PWD"退出0（/tmp/f3-cap-package.log）；bash tools/check-original-core-window.sh退出0（/tmp/f3-cap-window.log）；两个Python语法检查及git diff --check通过。本地无剩余失败。产物仅本地准备，未替换运行实例。最终GitHub完整SHA/PR/精确集中CI由发布交接回执列出，不借旧SHA成功。

## 13F3-D5 Windows P2 背压修正（2026-12-01）
Windows对完整7ba05938eaa38cbaa0a6d0b7c65184e556bd3bcf给CHANGES_REQUIRED：满控制队列会丢刷新action而使首offer绕过公告。旧CI46775770907双端已success但不算本修复通过。采用允许的原子容量预留方案：announcing准备前核完整目标<=64、control+targets<=64、含聊天的总输出+file64+targets<=128、实际bytes+file1MiB+targets*4096+60k余量<=4MiB，已有lease需释放；不满足直接LIMIT无context。actor内创建lane和完整公告排队，保留原有界公告优先/真实pump EAGAIN保持lease/硬失败终止，严格身份和加密不变。已有聊天/控制只要容量足够可保留；>64目标暂不能准备文件是明确限制，不伪称大网规模通过。
PresenceTests新增63条非presence仅余1槽却需2公告→LIMIT、64条再取lease→LIMIT、排空但保留lease→LIMIT/无context、释放后成功/能力公告先发；既有撤销旧lease拒绝/降级、UTF8/expiry保持。LANTRANS_CRYPTO_PYTHON="$PWD/build/crypto-python/bin/python" bash tools/check-original-core-integration.sh退出0（/tmp/f3-p2-full.log）；补部分容量断言后定向按check-ipmsg-core.sh原clang++命令重编PresenceTests运行退出0（/tmp/f3-p2-presence.log）。生产包/窗口结果见发布回执。下一Windows在同PR122对新完整SHA集中复审，Issue116及PR反馈。当前现场包未变/不重发，实体FAIL与NOT_RUN保持，三项用户tests/files不stage，不合并发行。
最终bash tools/build-macos-original-core-app.sh default、python3 tests/session/PackageTests.py "$PWD"、bash tools/check-original-core-window.sh均退出0（/tmp/f3-p2-production.log、package.log、window.log），diff --check通过，无剩余本地失败。未启动新包。

## 13F3-D6 能力修复新包复测准备（2026-12-01）
Windows review6142785227正式ACCEPTED最终9586294337f388ff364e530832c9032ce4bb6f72，CI46778440025 Windows21/Mac20steps全success。Windows新实例PID50144/192.168.1.3/唯一2425/新receive空已READY。Mac下载artifact15556258469，ditto解包、codesign --verify --deep --strict、合成gui900 bytes/hash核验全部通过；checkout dfc06298b3af8ebb77c54cdc37d30db2c7a2ad1e与review同tree3a12815125869e9036d5a1e5aaeca0056e5eb2f4。实际hash/路径见references/task-013f3-d5-retest.json，操作卡tasks/task-013f3-d5-retest.md。
本轮用户已授权换包测试，但当前无CUA桌面控制能力，不用其他脚本冒充UI操作。ps仍见旧Mac PID78080/utf8-fix-ci路径；新app仅下载解包未启动。由用户正常CmdQ旧实例并从新固定app启动连接，Mac agent核新PID/path/hash/端口；诊断B/A需用户读当前详情。Windows agent无需重换已核实例，只待本轮一份gui900保存核hash。资料不重编/重复CI，三项用户tests/files保持，不合并发行。

## 13F3-D7 完整请求拒绝细分（2026-12-01）
Mac新实例PID83854/实际D5路径/hash eb850.../唯一TCP UDP2425已只读核；用户给当前A state3/admitted221/dropped0/accepted2 complete2 rejected2 failed1，未授权/正文/撤销。无B均累计，不归两次人工测试/不反推失败瞬间版本。不重发重启。Issue116/PR123已派Windows真实MakeRecvPacket生成器逐项静态对照/必要公开测试key离线向量，不取用户原帧/内容。
新分支codex/task-013f3-request-reasons基于D6资料739fe75910b64bfb56219e30cc63e154d2db1cce，仅增加legacy outer/encoding/RSA/CBC/signature/fields/grant固定拒绝分类，原解析检查/异常重抛/总rejected/终态保持；modern解析异常暂统一outer。Host数组15 UInt32、Swift23白名单，有界/饱和/原锁/tick/stop flush复用，不改公开ABI/网络/严格身份授权。说明reviews/task-013f3-request-reasons.md。
LANTRANS_CRYPTO_PYTHON="$PWD/build/crypto-python/bin/python" bash tools/check-original-core-integration.sh退出0（/tmp/f3-request-reasons-full.log），包括新Swift要求真实非法TCP请求的outer/encoding/signature分类、全部8组CBC/目录图片/聊天；bash tools/build-macos-original-core-app.sh default、python3 tests/session/PackageTests.py "$PWD"、bash tools/check-original-core-window.sh均0（/tmp/f3-reasons-production.log、package.log、window.log）；diff --check通过，无剩余本地失败。未替换运行包。用户3项tests/files保持未stage，版本未改，不合并发行。下一Windows审本诊断增量及真实原生成器对照，Issue116/新PR反馈完整SHA/结论/范围/CI，接收后Mac决定固定诊断材料/单次必要复测；当前用户无需操作，根因仍未知，实体FAIL保持。

## 13F3-D8 日志和真实Windows向量核对（2026-12-01）
已读PR125完整894c974b2550e7e2b57cf0328c473a8d63375766及Issue116实际缓存证据；成功CI46825203972双端success。原blob424827bb1014721dda7aa9cd4fc3bfbfcfe8c628的公开测试fixture复制tests/protocol/windows-request-branch-reference.txt，独立Windows脚本verify_request_branches.py退出0（/tmp/f3-windows-branch-verify.log），含真实签名新EC但旧legacy缓存不更新。新仅测试archive入口直调生产request()，真实原4向量及fresh/hex通过parser+one-use grant，stale-key/presence/noUTF8精确outer拒绝，核actual command/suite/packet。Mac已在review6146249976正式接收测试/审计证据范围，不称现场唯一根因或生产修复。
新分支codex/task-013f3-transfer-journal基于PR124 head17708b2dfbda8eae1bf0d5ec60f35e3c1e9451c0，补Host128固定Trace ring与覆盖计数，角色/context/transfer/offer/request packet/实际command/suite/格式/elapsed/原错误/阶段；记录首进度及终态不逐chunk。Facade可选日志在更低预算丢弃而不关闭业务，丢弃计数随下条报告。Swift固定数字/阶段白名单、运行EXE SHA256、准备实际caps/context/动作结果、只在状态变化写file_event、context撤销与请求定位说明；默认滚动2份约256KiB/0600，内存128，导出白名单验证磁盘并跨启动合并，文件名/路径/内容/身份/key/原帧不入日志。文件IO失败只显示状态，不能改授权/传输。说明reviews/task-013f3-transfer-journal.md。
编译首个testRequest时发现MacFiles原为两archive共享对象，test seam链接未定义；改按生产/测试分别编译MacFiles并扩production nm隔离检查。首次Swift编译operation UInt32到UInt64需显式转换，已修。随后完整check-original-core-integration.sh退出0（/tmp/f3-journal-final-verified.log），含Host200 trace覆盖128/丢72且业务不停止、Facade暂停queue灌1000 trace仅接纳32而业务事件继续/丢968、真实Windows9请求向量、日志1600记录滚动权限/写盘失败/未知字段拒绝及所有真实文件目录图片聊天。追加跨启动/磁盘未知敏感字段过滤和file_event日志后定向按原swiftc构建及独立peer再运行，最终结果见下条。用户现场程序未切换/未重发，三项tests/files未动不stage，版本不变。
Windows任务D8W已同步Issue116/PR125：配套有界日志记录cached/advertised/selected hostStatus/keyCapa/command/suite，安全处理同key协商/有界刷新及回归；特别指出Mac聊天LT_CSign/Seal的EC40500004与文件LT_CSealFile的EC41d00004子集差异，不可每消息覆盖legacy能力或简单OR永不撤销。Windows需实现/反馈，不要求用户中转。下一集中审新日志PR与精确SHA/CI，Windows继续缓存修复；接收后再固定日志材料/必要一次实机。当前FAIL及后续NOT_RUN保持，不合并关闭发行。
最终追加日志跨启动导出/未知磁盘字段过滤、file_event状态与角色日志后，按check-original-core-integration.sh原swiftc命令重新编译，再运行LANTRANS_TEST_FILE_METADATA="$PWD/build/ipmsg-core/ui-file-metadata.jsonl" build/crypto-python/bin/python tests/session/OriginalCorePeerTests.py build/ipmsg-core/ui-integration退出0（/tmp/f3-journal-final-live.log）。生产bash tools/build-macos-original-core-app.sh default、python3 tests/session/PackageTests.py "$PWD"、bash tools/check-original-core-window.sh均0（/tmp/f3-journal-final-production.log、package.log、window.log）；最后补trace append失败仅丢记录分支再编译复核，结果见发布回执。diff --check通过；真实Windows向量fixture Git blob与PR125逐字节一致。当前Mac PID83854仍运行旧D5路径，未启动新日志程序。本增量仅日志与离线验证，Windows缓存修复待D8W，不能称实机恢复。
最后trace append失败分支的最终构建/包/窗口再次通过；按check-ipmsg-core.sh原swiftc重新链接ProvidersSwift至最终test archive并运行退出0（/tmp/f3-journal-final-admission.log），含1000 trace/32可选admission/968丢弃/业务继续，production nm无LT_ICTest/ProducerTestHooks/testRequest。最终没有本地失败残留。

## 13F3-D9 PR128接收及同批实测材料（2026-12-02）
用户要求基于PR128/Issue127/116继续布置测试。已读取最终a0704c63a078da9caefbca19bb38cf3174d801b4的23文件，审实际FileCapabilities、原CheckVerify来源捕获、RecvDlg本次signed offer suite/epoch/key/source/expiry/cancel及per-file尝试、Host cache不覆盖/unsigned ANS限制、双层ring/异步磁盘/导出合同、真实生成器回归；无阻塞修改，Mac review6148403677正式ACCEPTED。本机按PR128最新WindowsRequestTests.cpp clang++链接已审同生产parser的test archive，在PR128 fixture目录运行10项exit0，audit.repaired通过真实parser/one-use grant；最初执行命令相对路径错误未运行，随后正确工作目录重跑全部通过，未冒称执行Windows程序。
最终CI46846280269现run_attempt2 success：attempt1 Windows成功/Mac取消历史保留；attempt2两端所有steps成功。取artifact15588911930/15587766665，ditto解Mac zip、codesign严格verify、生产nm无TEST/testRequest、manifest/sourceSha/EXEbytes/hash/全部6样本hash通过。checkout dd4826e905f455a9bfaee6dde56b47dc8bb8506c与review同tree99f7f6f082eea12f8fd076e5d3d3eea2d08c8d5e。清单references/task-013f3-d9-retest.json及tasks/task-013f3-d9-device-retest.md；唯一gui900及新空receive准备。
Git tarball下载45秒超时，改从已审b66b5be1基线archive加最终23个REST文件，逐blob核对，临时index构树严格等于99f7f6f...；导入GitHub原始不可变commit元数据，建codex/task-013f3-d9-device-retest于最终a0704c63，用户三项tests/files修改原样携带未stage。首次树校验误用trees API返回的commit标识而非git/commits.tree，已纠正并核所有blob无差异；无修改远程生产代码。
Windows本轮D9材料/正常换新实例任务已派Issue116/127/PR128，要求回当前IPv4/PID/path/hash/唯一2425/空receive及日志READY，不沿用旧50144/旧包。Mac材料已核但尚未切运行程序；下一双方新实例及诊断B→明确SEND-ONCE+Windows正在配合→一次gui900/save/hash及两端日志→Mac汇总。用户已有测试授权不重复泛问，新的信任动作仍正常当次确认。资料only不重编/重复CI，不合并关闭发行，旧实体FAIL/其他矩阵NOT_RUN保持。

### D9.1 Mac 正常换包与连接前日志回执（2026-12-02）

CUA正常退出旧PID83854并确认2425释放，启动build/task13f3-d9-ci/mac-extracted/LanTrans.app；ps -p 4351 -o pid=,etime=,command=及shasum -a 256实际EXE再次确认当前PID4351/固定D9路径/hash ca7a8d15913ff85875ac4458f1d3392a2a28134ce5e86092e37d10c7f21e77b9。真实窗口诊断显示未启动、准入0/丢弃0/文件请求暂无记录、日志ok；session930A4814-BCA0-4821-9CE4-8A0229916DA9/sequence1仅session_start。读取默认脱敏日志并保存build/task13f3-d9-ci/single-test/evidence/mac-preconnect.jsonl；这仅连接前基线，连接后B仍待取。

通过gh api --paginate --slurp核Issue127/129/116完整评论页及PR128审阅/head，10:02 UTC尚无Windows本轮新实例READY；PR128 head仍为完整a0704c63a078da9caefbca19bb38cf3174d801b4。Mac换包/日志可读完成，当前未连接、一次gui900未发送，Windows保存/跨端同offer日志为NOT_RUN。下一owner Windows agent直接执行Issue127已派准备（非新审阅/非等用户转述），回当前IPv4/PID/path/hash/唯一2425/空receive/指纹；Mac收回执后正常连接/取B/即时SEND-ONCE并汇总。当前不盲重发，不新增编译或CI，不改用户三项tests/files。

### D9.1 Windows本轮就绪、Mac连接待首次信任（2026-12-02）

gh完整分页已取得Issue127#7342323354、PR129#7342324579和116#7342326146。本轮Windows实际PID14632/192.168.1.3/固定EXE hash67ec3bc431a6e2e887d7ed9a87b752313bf8a832c6a0d231f423de5c3411be62，唯一TCP UDP2425、新receive空；6样本和GUI日志导出已核，session6535b08b-fdbe-4846-bab9-2ff563fa299b sequence1..3/日志ok/丢弃和写盘失败0。其READY_PREPARED不等于即时保存ACK。
Mac ps/shasum/wc再次核4351/固定runtime/gui900 hash及900bytes；CUA真实输入当前IP并连接，出现首次信任，公开完整指纹53953f6fd5ecfbc55733f0009abbbea6a59bb731e91df3045176df26443170d1与Windows回执一致。已在当前提示处通过request_user_input_async向用户请求当次接受，尚未点击；当前默认日志仅session_start(sequence1)，await-trust快照及Windows回执保存在build/task13f3-d9-ci/single-test/evidence。lsof可见本实例UDP2425，尚未准备文件lane不冒称TCP listener就绪。
当前发送/保存/最终传输日志仍NOT_RUN，未构建或重跑CI，未清pin/cache或重启。下一owner用户完成当次首次信任确认后Mac正常接受/读连接后B，再给Windows SEND-ONCE并收即时保存ACK，单次gui900/120秒内保存/核900及hash、两端同offer/requestpacket日志。已在Issue127#7342443018及PR129#7342443425同步等待信任，不要求用户中转Windows。三项tests/files未改未stage。

### D9 双向基本文件链路成功，收尾证据待Windows（2026-12-02）

用户明确反馈本次双向文件均顺利完成，已接收为现场成功。Mac agent CUA只读核当前固定app PID4351：已连接/已确认聊天身份，发送1874bytes已发送、接收1948bytes已保存；不重发、不代点首次信任。默认日志同session930A4814-BCA0-4821-9CE4-8A0229916DA9：Mac→Win offer300913195/packet1796207910/command00c00862/suite41900004/format1，native完整→authorized→body→sent done1874/error0；Win→Mac offer1796207926/packet133367118/command00c00860/format2 saved done1948/error0。native/facade dropped0；GUI诊断state3/admitted344/dropped0，六类阶段各1、无请求拒绝，日志ok/memory_evicted0。ps确认进程持续运行。

CUA诊断导出到build/task13f3-d9-ci/single-test/evidence/mac-posttest-report.txt，文件回读21279bytes/hash c299b1699f1bdca1a4a35798c8ac7a06d76df5f89f2f32fa00829fd151463a29，sequence1..48；前32条固定白名单数字日志及结构化结果保存docs/references/task-013f3-d9-*，说明reviews/task-013f3-d9-device-results.md。仅记录传输元数据，不读取/上传实际文件内容或文件名。首次写入脚本stdin编码失败，未修改文件；改用ASCII脚本及apply_patch后重新完成字段白名单核验和文档写入。

实际1874/1948与原gui900不同，源目标hash尚未对照，固定900用例未覆盖；接受用户成功并保留准确边界，不要求重复当前两份。事前连接后B没有agent采集，不能补写。下一Windows只收现有两次日志/实例存活及已知文件size/hash（不读正文、不重发/重启/清缓存），标识13F3-D9::WINDOWS-POSTTEST-RECEIPT；已派Issue127#7342610932/PR129#7342611382/116#7342611853。Mac收后关联同offer/packet并进入13F2第4项剩余合成文件矩阵准备，再目录、图片、取消恢复；当前不新增发送或CI、不合并关闭发行，3项用户tests/files未stage。此前等待首次信任已由现场操作者完成，不再重复询问接受。

结果manifest与提交的数字日志已脚本核sequence1..32、两offer阶段序列、实际command/packet/done==total/error0及丢弃0、证据SHA256一致。另从本轮已核Windows artifact复制现有五份合成样本至build/task13f2-files/send（900、空、17字节、中文名、1MiB），逐份size/hash通过，receive为空，清单expected-files.json已生成；只是后续矩阵准备，没有传输。diff --check通过；本轮无生产代码修改，不重跑CI。

## D9 Windows收尾接收及13E2B6自动联系人（2026-12-02）

用户要求继续下一真机且默认自动联系人。已读Issue127#7343118969、PR129#7343170155、116回执，REST取得Windows完整c53173f71a10a026aeac6e646404c993de60856f（parent5b3a38962），仅3文件，逐blob及临时index tree核相等并导入原不可变commit，保留3项用户tests/files修改；新分支codex/task-013e2b6-auto-contacts基于它。独立核21条Windows数字记录digest1b440daf...及两offer/packet/command/done/error与Mac相等；正反body总量1874/1948，complete的done一致。第一次校验误要求反向complete也带非零total而失败，读原记录后改按同offer的body.total加complete.done关联，最终通过。Windows ring覆盖336/连续native1..464/无gap如实记录，不称Windows dropped0。正向目标hash已核40b188...；反向fc68b9...仍仅候选源，Mac不掌握原源/保存目标完整路径，不搜私人目录；严格hash对照待补，不阻断用户及双端native基本PASS。D9结果JSON/说明已更新，无重传。

Issue130为13E2B6。复用原核已有广播/Presence，app onAppear默认browse，无目标IP时不选首响应/不产生信任；联系人按钮按当前行在线状态接完整identity/IPv4/port，沿原ticket/fingerprint确认。切换正常Free旧core后新UI generation，清旧文件/预览/选择票据/会话记录；旧回调/面板/信任不得作用新联系人，附件忙和非空草稿阻止切换，同端点重复点选不重启，身份不变但端点变化可重连。当前仍单个活动会话，无并发或磁盘多会话历史；手动IP折叠备用，诊断和原聊天/文件/目录/图片入口保持。Windows生产源、原核C ABI/网络协议/版本/图标不改；本功能未编号发布，不自动升版。原D9运行实例未替换，未发送新文件。

本地检查：按check-original-core-integration.sh原swiftc命令链接现有test archive后，LANTRANS_TEST_FILE_METADATA="$PWD/build/ipmsg-core/ui-file-metadata.jsonl" build/crypto-python/bin/python tests/session/OriginalCorePeerTests.py build/ipmsg-core/ui-integration退出0（/tmp/auto-contacts-integration.log），含真实browse发现→点选→原信任及全部8组Windows请求/聊天/checked文件/目录/四格式图片/取消恢复。模型测试使用production archive构建ModelTests.swift，覆盖同名/离线/过期行、忙/草稿阻止切换、旧generation/退出取消排队和同端点/改端点分支；最终结果见发布回执。工具入口已将本模型测试加入集中CI。bash tools/check-original-core-window.sh退出0（/tmp/auto-contacts-window.log），离线渲染已实际看图，联系人在线/离开/离线、选择标记及折叠IP可见；该fixture图不是真机互通。生产swiftc单编退出0，bash tools/build-macos-original-core-app.sh default及PackageTests均先前通过；补端点重连模型后最终包正在重核，结果见发布回执。仅build产物，未启动替换用户程序。diff --check无错误，三项tests/files不stage。

下一：整个联系人增量完成本地验证后同一最终PR/完整SHA集中ci:full双端验证与Windows静态审阅（Issue130/对应PR，汇总116），不为每个子项再跑CI。接收后Mac固定成功同批材料并沿tasks/task-013f2-next-matrix.md先R1.1自动联系人/点选/文字，再R1.2双向五份固定合成文件块，后目录、图片、取消恢复。当前Windows无需新代码/发文件，已同步Issue127/129/116/130，用户不重复当前成功两份。不合并关闭发行。

最终端点重连模型补齐后，production archive链接ModelTests并运行退出0（/tmp/auto-contacts-model-final.log）；bash tools/build-macos-original-core-app.sh default和python3 tests/session/PackageTests.py "$PWD"再次退出0（/tmp/auto-contacts-final-package-build.log、/tmp/auto-contacts-final-package-check.log），含最终NSLocalNetworkUsageDescription/生产包签名、版本/官方图标/依赖/源码notice/测试隔离检查。最终本地无剩余失败，产品版本仍0.3.4；最终集中CI/审阅状态以GitHub回执为准，不借旧CI成功代替本增量。

## 13F2-R1.0 同批新包及自动发现观察（2026-12-02）

用户说Windows已通过回执并要求继续。gh完整分页读130#7344015910、116#7344017904和PR131 review6149888737：完整81fc076141b3cd7d2e81478247ff4f4426dbb38e正式ACCEPTED，无阻塞项。精确CI46869145972 attempt1 completed/success，Windows143418374216全部21步骤/Mac143418373508全部20步骤success，无失败/跳过；初始无标签run46869140104 skipped不混当通过。独立Git API核checkout2683645807b11b033c6a6439969a449bdb266343与已审head同tree22cbe36fb3e8a202d2e1b8ccd08d4ec23a46af81。新资料分支codex/task-013f2-r1-device基于最终已审runtime，3用户tests/files修改保持。

下载artifact15596559327(Mac)/15596858824(Windows GUI)。gh run download连接过慢54秒未完成，正常SIGTERM仅终止本轮两个下载进程；改gh api zip首次45秒超时仅下部分，不使用不完整文件。最后240秒超时预算的非阻塞下载完整完成，逐外层size/SHA256与GitHub digest完全一致，ZIP CRC/安全路径后解包；未重跑CI。Mac内层ZIP4361113/hash e42b72176a3a7f6bd1c093651f41fec701b1d9b9cf980cbc591cb3a53249d1e2，实际EXE3364272/hash904d76b519abf0cf21aebcf5827458f41b718147892a41790be45a38206014ab。Windows EXE4275200/hashcbc57dc14c76dc7e40dea6f3232ee81f6c648f62471ced01e16898029ac82a9b，manifest checkout一致。全部6样本hash/size、Mac codesign --verify --deep --strict、nm生产无LT_ICTest/testRequest/testReplaceEndpoint、version0.3.4均过；matrix/send复制同6份样本，receive新空。清单references/task-013f2-r1-materials.json及卡tasks/task-013f2-r1-materials.md。

旧Mac窗口无草稿/活动传输，经CUA正常CmdQ旧PID4351，ps确认退出/lsof确认2425无owner；CUA启动build/task13f2-r1-ci/mac-extracted/LanTrans.app，新PID9260/固定路径，UDP2425唯一owner。实际没有输入IP，真实GUI自动出现在线Max-Laptop联系人；尚未点选/信任/发送，文件TCP lane未准备不冒称TCP监听。默认数字日志新session5EA3501D-B25D-419F-87DF-BBDA7322CFC5 sequence1，浏览基线及旧session白名单保存在本轮evidence。自动列表出现为已观察，Windows新实例未READY，不能预填本轮双向/文件通过。

Windows唯一R1.0动作已派130#7344261828/131#7344262258/116#7344262717，后以130#7344360958/131#7344361765/116#7344363209补交叉核EXE及Mac自动联系人观察。对象Windows执行端，直接正常换同批新EXE并回当前IPv4/PID/path/hash/唯一2425/新空receive/公开指纹/session/日志，保持能实时配合，不沿用旧D9 READY。Mac收到后点选、正常信任确认、取B并协调R1.1两条固定UTF8送达，再R1.2五固定样本双向块。新文字/文件均NOT_RUN；用户不需现在手填IP或中转Windows。资料only不触发新全量CI，不合并关闭发行。

### R1.1 自动点选连接、Mac文字送达（2026-12-02）

已拉取Windows本轮新实例READY 130#7344892799/132#7344894414/116#7344896240：PID19416/IP192.168.1.3/新EXE4275200 hashcbc57dc14c76dc7e40dea6f3232ee81f6c648f62471ced01e16898029ac82a9b/sessiona5aa9726-60bf-4809-81e2-91a52694bcef、唯一TCP/UDP2425、receive空。旧14632已正常退出；材料及当前公开fingerprint与固定本轮一致。Mac首次CUA调用因闲置reset未执行，下一调用正常重初始化取得固定app；没有用其他脚本替代GUI。

Mac真实GUI点在线自动联系人（从未输入IP），正常关闭浏览core后等待原公钥确认。显示完整fingerprint53953f6f...43170d1与Windows及此前用户已确认同key相等；点击接受前工具提示用户已更改app，重新读窗口已经连接/已确认，未重复点击。取连接后B：state3/admitted40/dropped0、文件暂无请求、日志ok/当前memoryevicted0；已读默认文件保存本session sequence1..16基线并提交数字日志，不将导出里的旧D9 session混当本轮。ps/hash确认9260及固定EXE一致，lsof确认本实例唯一UDP和TCP2425，文件入口已可用。

先派R1.1 TEXT-ACK-REQUEST 130#7345491180/132#7345491800；等待观察ACK期间实际未收到。因固定文字不受附件120秒保存限制，用户已授权继续测试，协调顺序调整为先完成单方向文字；CUA仅发送一次“R1.1 Mac → Windows 中文 👋”，真实卡片显示送达/草稿清空，不重复发送。随后派MAC-TEXT-DELIVERED 130#7345598648/132#7345600278/116#7345600768：Windows核现有收件1次、只回固定R1.1反向文字一次，同时回R1.2-MAC-GUI900-RECEIVE-ACK，准备新work/receive-files/mac-to-windows/gui-900.json且目标不存在。文件仍等明确即时ACK才发一次，120秒内保存；不提前offer或沿旧卡。最新核GitHub仍本方交接，MacUI尚未观察固定回信。

五份固定样本重新核size/hash通过，本轮receive仍空，无文件发送。docs/references/task-013f2-r1-progress.json记录准确局部结果，connected-baseline.jsonl仅本session16条数字记录；自动发现/点选/连接与Mac单向送达已观察，双向文字Windows独立观察和文件/目标hash仍待。下一owner Windows执行端完成现有一条收件/一条固定回信及即时保存ACK，Mac收到后继续文件，不需用户重复填IP或传旧文件。无runtime改动/构建/CI/合并关闭发行；3用户tests/files未stage。

### R1 用户双向成功反馈与联系人栏精简（2026-12-02）

用户自行测试后明确双方文字/文件仍成功，已更新progress.json为用户现场成功；具体固定样本/源目标hash覆盖未由此推断，不再要求重复旧固定文字或旧两份文件。用户要求左栏以联系人为主、手动IP改小加号弹窗。新分支codex/task-013e2b6-contact-sidebar基于资料15ed9bbcb1ef913595e6354970e7430842f52621；仅改SwiftUI：联系人标题右侧＋打开独立IP弹窗，取消不改model.ip，提交才沿原connectManually；附件忙/非空草稿继续阻止连接并在弹窗提示。去掉发现模式重复“当前设备”卡片，选中标记留在联系人行，自动发现仍默认。未改原核/网络/身份/传输逻辑，版本不变。

本地bash tools/check-original-core-window.sh退出0（/tmp/contact-sidebar-window.log），实际看离线渲染图确认联系人/小加号/列表布局；bash tools/build-macos-original-core-app.sh default及PackageTests执行结果见提交回执（/tmp/contact-sidebar-build.log、/tmp/contact-sidebar-package.log）。未替换当前用户运行实例，不称新弹窗真机已测；新本地包build/macos-app/LanTrans.app。UI小改不为此逐项重跑双端CI；交Windows定向审阅后随下一集中包现场看加号/取消/添加及自动列表。3用户tests/files不stage，不合并关闭发行。

### R2 新侧栏真机与目录/图片准备（2026-12-02）

用户说审阅已过继续测试。已读Windows review6151424667/130#7346535823/116#7346538573，完整3f903932ddbcabd0eec210516004dea10f5c78d7定向ACCEPTED，无阻塞项；本小UI增量不要求另跑双端CI，不能借PR131云端结果称新UI SHA已云端通过。生产源码相对HEAD无差异，已核本地正常包签名及此前PackageTests通过，复制到固定build/task13f2-r2-ui/LanTrans.app，EXE3502144/hash3d524be76d6091d1e2dcadf6bc524660d2a3ebe63631c2a8e47a761d8b5dbdbe。这是本地已审UI增量包，不是新同批云端artifact；Windows生产源和引擎没有变化。

CUA旧9260窗口草稿空、旧传输均终态，实际已见固定文字送达/反向文字及2664发送/258005保存，未读文件内容。正常CmdQ并核进程退出/2425无owner，启动新固定app PID13381。真机已观察自动发现Max-Laptop、联系人栏小＋打开弹窗、空地址提交禁用；输入文档测试地址192.0.2.10后取消，回自动列表未连接该地址，重新打开为空；构造未发送合成草稿后输入地址，显示草稿提示且提交仍禁用，取消保留草稿，随后仅清理本次合成草稿。没有发送或接受新公钥；手动提交/活动附件忙保护现场仍NOT_RUN。已按每段CUA结果发完成标记。

目录合成样本build/task13f2-r2-ui/send/目录 资料包含zero.bin、嵌套/中文17.bin、嵌套/empty空目录，文件hash复用原fixture；四格式图片复制tests/fixtures/task13f/source.*，逐实际hash记录，receive新空。材料及UI检查见docs/references/task-013f2-r2-ui.json。不重复已成功用户文件；下一Windows核当前实例/hash/IP/公开指纹及空目录，保持现有已审Windows引擎包，无需为Mac纯UI重编Windows；回目录单次接收即时ACK，Mac先手动添加实际对端核流程，再一棵目录/落盘树hash；随后反向目录、四图片和取消恢复。未发新目录/图片、未重跑CI、不合并关闭发行，3项用户tests/files未stage。

## 13E2B7 在线／隐身（2026-12-02）

用户确认当前样本目录/图片均双向成功，接收为USER_REPORTED_SUCCESS，不扩大为所有树hash/格式/取消恢复已通过。新增要求默认启动持续发现、顶部右侧在线/隐身、移除发现/断开；分支codex/task-013e2b7-visibility，说明tasks/task-013e2b7-visibility.md。生产SwiftUI已移除两按钮，原非原核备用路径不变；状态默认每次启动在线，运行中保存于transport，重建core在Start前应用，失败不改UI状态，切换期间防重复。

原核串行目录setVisible复用ENTRY/EXIT：清旧queued和leased presence、隐身向广播/已知端点最多48目标尽力EXIT，阻止后续ENTRY/ANS/NOTIFY，仍接收他人presence；上线重新ENTRY。文件能力刷新遵循隐身，文件/聊天既有context保留，公钥协商保留（不是网络匿名）。新增固定宽度本地C ABI LT_ICSetVisible，旧接口/Windows生产源/网络字段未变，wire-protocol已说明；Windows需特别核公钥/已有消息不能使隐身host重置在线。UDP EXIT丢包时沿既有45秒expiry，不承诺瞬间全网一致。

真实PresenceTests新增leased旧在线不可发、EXIT、隐身收对方ENTRY更新联系人但不回在线ANS、profile/away/tick抑制、恢复ENTRY；初编新变量exit与原用例同名失败，改visibilityExit后最终完整LANTRANS_CRYPTO_PYTHON="$PWD/build/crypto-python/bin/python" bash tools/check-original-core-integration.sh退出0（/tmp/visibility-integration.log），含新presence/模型切换成功失败及原全部聊天/Windows请求/文件目录图片取消恢复。bash tools/build-macos-original-core-app.sh default、PackageTests、check-original-core-window.sh均退出0（/tmp/visibility-package-build.log、package.log、window.log）；实际看渲染图，品牌右侧状态/联系人/加号、无发现断开按钮。diff --check通过；新包未运行，当前用户仍PID13381旧R2界面，无新状态实机PASS。版本0.3.4不变，未编号发布。

下一Windows审完整最终SHA/真实EXIT与Host在线历史更新、公钥协商不复活、队列/lease/重连状态；同最终PR整批ci:full一次双端CI，接收后Mac固定新材料单次在线→隐身→在线真机（包含等待广播周期、他人列表离线/历史、Mac持续发现、重连不意外上线）。当前不需要重传目录图片用户文件；不合并关闭发行，3项tests/files未stage。

### 13E2B7 同批取消日常人工指纹确认（2026-12-02）

用户明确认为局域网使用不应人工去对方电脑核密钥，要求Mac自动交换/缓存/校验。已按产品授权改原核Swift transport：只对用户所选identity+IPv4+port且原核已验证的proposal自动调用既有ticket/fingerprint确认与Store首次记录；同key重连直接完成。纯browse不选首响应/不缓存所有人，不自动覆盖已记录身份的冲突key，原Store检查、签名/加解密及文件授权不变。界面移除“首次使用需核对公钥”和抄指纹指引，正常流程不再发kind3人工信任事件；人工票据负例模式仅测试构建，生产nm检查其不出现。此用户新要求覆盖早期每次人工确认的交互约定，不扩展到跳过密码学校验。

真实integration改为无弹窗首次自动记录及同key重连、旧人工答案不影响新连接；原两个替换ticket负例和其他回归用test-only人工路径保留。完整check-original-core-integration.sh退出0（/tmp/automatic-trust-integration.log），首次及缓存重连PASS、原文件目录图片回归通过。初production编译constant自动分支有不可达else警告，改为test-only人工分支加生产单一自动调用后定向重新编译/独立peer执行，最终结果见发布回执。正常生产构建/PackageTests/window-render初轮均过；最终无警告分支再次构建/包/渲染结果见回执。当前用户运行实例未替换，没有新的自动信任实体PASS。

本改动与在线/隐身同批更新PR135（非另开小步CI）；提交前暂移ci:full避免中间提交全量跑，最终SHA发布后集中加回。Windows需重新审最终完整SHA的自动首次缓存/已有冲突拒绝、仅所选peer、ticket/端点与旧回调隔离及生产无test开关，不能沿旧eeae51b6审阅/CI接收新SHA。接收后新包实体应无需人工核指纹，在线/隐身与自动连接一起验证。3用户tests/files不stage、不合并关闭发行。

最终无不可达分支版本按原swiftc命令重新编译ui-integration，独立OriginalCorePeerTests.py退出0（/tmp/automatic-trust-final-integration.log），再次包含首次自动缓存、同key自动重连及所有原回归；最终正常生产build/PackageTests/window-render均退出0（/tmp/automatic-trust-final-build.log、final-package.log、final-window.log），生产无testAutomaticTrust符号，无不可达分支警告。最后仅修正测试打印文本中的旧“重连需人工”描述，无断言或行为变更。最终diff --check通过，本地无残留失败。

### PR136 Windows 状态菜单接收与合并判断（2026-12-03，Asia/Shanghai）

已拉取 Windows PR135 review6152753583（完整5c3bf35536ba04825c3cbee334f9f1173dbe48cd、COMMENTED/正文ACCEPTED）及新增PR136完整7a727034510a17a96d191617d87a757ad87f5a1d、base5c3bf355...、16文件回执。Mac独立静态审阅固定uint32 ABI/串行切换、清延迟presence/两类发送层抑制、EXIT/公钥聊天不复活、文件lane不重置、UI确认后提交及错误回退/草稿和底部设置，结论ACCEPTED，无已发现阻塞项。实际菜单图已查看。详细命令、证据与下一owner见 [审阅记录](reviews/pr136-mac-merge-readiness.md)。

首次隔离Git补丁恢复未应用成功，后用patch恢复并逐16文件Git blob核对全相同；直连fetch无响应后终止本次进程，按既有代理单命令git -c http.proxy=http://127.0.0.1:7890 -c http.lowSpeedLimit=1 -c http.lowSpeedTime=20 fetch --no-tags origin refs/pull/136/head:refs/remotes/origin/pr136-review成功，未改全局设置。实际两提交git diff --check及merge-base --is-ancestor均退出0；Python AST和XAML解析/重复Name检查通过。隔离no-index检查返回1表示目录差异且无whitespace错误，不冒称该命令exit0。未在Mac执行Windows DLL/WPF，WPF本地PASS来自Windows回执。

精确CI46924381847 attempt1/workflow_dispatch/head7a727034... completed success，Win143614867173共21步/Mac143614866249共20步全部success。已下载日志核visibility.py确实执行、隐身双向聊天与公钥、心跳抑制、恢复以及加密文件分段请求/接收流中切隐身PASS；不是只看绿色摘要。未新增CI。新同批artifact IDs15632700218/15631132524/15630129138未过期，但未下载启动或核包内hash，不能记READY/实体PASS。

GitHub PR135/136当前mergeable=true/clean，PR136可合入其目标PR135开发分支；main仍d89c3a2824d8a9f00173cb8895675e103559862b，PR136相对main104提交，76个open PR中沿本base链69个，不能把合并这一层称为整批落main。无required status checks不等于验收完成。建议本次在线/隐身及自动密钥的同批实体通过后集中收口main，不逐小PR重跑CI。当前用户询问可否合并，本轮只审阅判断，不执行合并关闭发行。

下一owner Mac固定同次成功CI双方实际包/hash/单次状态测试卡，再交Windows换新实例READY；双机在线→隐身→在线、绿点/历史、隐身继续发现、公钥/已有消息不复活及Mac自动密钥/同key重连仍NOT_RUN。反馈Issue134/PR136并汇总116，不沿旧READY、不重复成功用户文件、不清缓存或身份。本地独立资料分支codex/review-pr136-merge-readiness基于已审Windows head，三项用户tests/files修改保留未stage，PR135/136原head均不移动，无版本增加。

Mac PR136正式回执 review6155474978（https://github.com/Tinkerzyx/Lan_Trans/pull/136#pullrequestreview-6155474978）已发布，COMMENTED/正文ACCEPTED，绑定最终完整7a727034510a17a96d191617d87a757ad87f5a1d。资料提交与Issue134/116同步位置见GitHub随后回执。

### 13E2B8 本地界面批次上传与融合（2026-12-03）

用户已确认本地连续修改并明确要求“推云端双端构建和代码融合”，此次允许上传并推进汇总合并；不属于正式发行。分支 codex/task-013e2b8-ui-integration，基于 Windows已审7a727034...及资料211641b...。增量联系人精简/用户原图状态按钮/初始无焦点/左右气泡及#183E76不透明白字/内容收缩附件/Enter发送Ctrl换行及IME marked text保护/文件目录拖放同一原发送路径和异步binding复核，详见 tasks/task-013e2b8-ui-integration.md。

各本地版本 build-macos-original-core-app.sh default、check-original-core-window.sh、PackageTests.py 和 diff --check通过；最终 WindowRender 加真实原生输入组件键盘检查和 text.txt49字节等待卡，初NSImage.name属性编译错误已修为setName，最终日志/tmp/ui-batch-final-render.log，旧错误不算PASS。原用户三项tests/files未stage，不把这些修改的本地结果借作云端fixture。没有新网络协议、生产身份开关或版本增加。按本次用户授权用一份指向main的汇总PR，集中一次精确最终SHA双端CI并交Windows审；通过后整合main，不逐历史子PR重测，不发行或冒称新实体矩阵通过。完整SHA/Issue/PR/CI在发布回执补充。

### 13E2B8云端结果与13E2B9附件草稿本地候选（2026-12-03）

PR138（main汇总）固定86bf6cb3273211e997ef06e9d55b5dbaf30e15bb已推，Issue137；集中46939086530 attempt1/workflow_dispatch最终success，Windows143668477575/Mac143668478190均success。job成功时部分step元数据短暂仍in_progress，未据此冒称逐步全success；总体job/run已核成功。接收请求和结果已发137/138/116，最终结果评论7354864142/7354864636/7354865127。尚无Windows新ACCEPTED回执，main未动；当前按用户融合授权等本最终head审阅后合main。

用户在CI期间新增附件列表需求，独立本地分支codex/task-013e2b9-attachment-drafts，不修改PR138。参考Win AddAttachments/UpdateAttachments/Send，Mac实现多选普通文件/多个目录/混合拖入先入待发列表，可移除清空，Enter/发送后固定source逐项复用原offerFile；当前完成再推进，暂停不重发已提交项，失败保留未完成项，context变动停止。专用图片按钮保持原路径；不是Windows多附件单包/一次保存全部。详见tasks/task-013e2b9-attachment-drafts.md。

本地最终build/window+新AttachmentDraftTests/PackageTests/diff检查通过，完整原核集成（真实目录四图/checked撤销恢复）通过，日志/tmp/attachment-drafts-{final-window,final-build,integration}.log。实际看离线列表布局。新增实体多项拖放/批次接收待用户现场；不借旧云端CI称新批次已过，不自动发送用户文件。三项原tests/files修改保留未stage。此候选仅本地，后续确认后整批提交，不为本次新小步追加云端构建。


### PR138合入main与13E2B9集中上传（2026-12-03）

已拉Windows review6156788729/Issue137#7355154599，接收完整86bf6cb3273211e997ef06e9d55b5dbaf30e15bb，无阻塞；复核46939086530 success和head/base后REST sha守卫merge成功，main merge dbf86f20db335179050eff5ef8fecb7f37069ca1。Git树fbc048fc31a638cbb67c83e0e0403bb77173c75f与已审head相同。全量fetch曾unresolved deltas失败，改单main ref并fetch.unpackLimit=1成功，未触碰用户工作区。

用户本轮要求上传新附件列表/整行点击并清理旧PR，已在13E2B9补异步offer pending锁/每offer独立token/旧completion隔离及相应负例，build/window/PackageTests/diff检查通过，最终完整原核回归日志/tmp/attachment-upload-integration.log另核。用户三项tests/files原修改仍不stage。任务卡tasks/task-013e2b9-attachment-drafts.md写明最终同SHA CI、Windows接收和Mac随后main融合；这不发行或称新实体多项全PASS。

旧PR清单核75个open中71个head已在main，4个非祖先（125/111/93/58）保留。部分侧支历史树在本机未取全，不能进一步断言其改动已全被替代；不会据此误删。GraphQL大批关闭初遇502，后改3个一批、每次重读state/head再关闭，最终执行结果在GitHub任务回执；远端分支删除仅main祖先且不作仍开放PR的base，并用精确SHA lease。源代码提交/审阅历史保留，无本地分支或文件删除。


### PR140 Windows CHANGES_REQUIRED修复（2026-12-03）

已拉review6163821991绑定旧f3423eb8414bbdc7e45fe6df09e1984fe86aec88，CI47018083463 Windows143952569474 success/Mac143952569138失败AttachmentDraftTests:46 exit133，后续10步skipped。不是Windows未审或云端runner未启动，失败版本不合并，前批main dbf86f20...及其CI47017281968 success不受影响。

已修断开/withdraw丢失accepted active in-flight的生产缺口：集中helper先保留未完成项再清绑定/cards/旧token，完成项不重排；bound context三种中断×完成/未完成及旧callback/event测试通过。旧生产模型+新负例实际exit-5，修复后exit0。原CI暂停断言包含URL数组相等；已本地证明同目录不同末斜杠URL不等但path相等，测试改精确path/id并保留offer数和状态检查/失败诊断，增加目录URL两表示去重；原CI无值不能称唯一根因已确认，待新同SHA云端验证。

两条if rg符号guard已移为Python gate，无rg依赖且缺失/空/坏编码nm输出失败关闭，新增SymbolGateTests正反例接入check-ipmsg-core。PATH仅系统目录的实际production build和gate通过（/tmp/pr140-fix-no-rg-build.log），window+输入组件+附件新旧回归（/tmp/pr140-fix-final-window.log）、PackageTests及diff检查通过；完整原核integration日志/tmp/pr140-fix-integration.log见最终结果。新工具tools/check-ipmsg-core-symbols.py及测试为本批，三项用户tests/files继续不stage。修复继续同PR140/139并一次最终双端CI后交Windows复核，不启动用户实例/不发文件/不发行。

最终完整check-original-core-integration.sh退出0（/tmp/pr140-fix-integration.log），含符号gate负例、原队列/监听/加密聊天、Windows实际文件请求向量、原目录树流与四图片格式checked收发及context撤销恢复。无待修本地失败。原用户tests/files修改未stage；本轮只上传PR140修复，等待新完整SHA集中CI和Windows接收，不沿旧f3423eb结果。


### 13F2-R3 同批换包、正向用户确认及真实目录反向失败（2026-12-03）

固定实际runtime为已融合main完整0ffb8d9c128f8ab45ee063e96e2814c4f704ea2e，整合CI47045326380双端全success。Windows READY142#7369577700绑定同批4291584bytes/hashcc7743074c5e196ec7c7e678c9ceb59e23dcf019b0babbc4f8074b85be1832f0。Mac正常退出旧local preview和额外旧测试实例后换同批4177600bytes/hash0843a473a2d97410dba49155f9320418eb5fef9ac2beb5198530395fe522d2ca，自动发现/连接。首次新实例文件选择期间退出，未offer、无找到的崩溃报告，原因未定；恢复同包后当前session5BE9BBD6-3DB2-4725-93E5-922872B28DA7，ps/lsof/hash已核唯一当前实例。具体PID/path/旧session基线和新session完整快照留本机ready，不能把退出前基线当新实例证据。

用户接管实机UI后报告正向测试完成，目录内嵌目录/文件和空目录均按预期接收。Mac当前session恰3次offer，43280840/41/42分别request1796282386/2411/2435，完成29/17/21bytes且error0。源固定样本全部size/hash重新核验，49条数字证据refs/task-013f2-r3-mac-send.jsonl；Windows目标hash仍待现有结果补核，不要求重传。预览4→4→3/拖入没有agent独立完整观察，不补造截图或即时ACK。原R3.0 READY不是具体offer接收ACK，agent未代点发送；后续传输由用户现场操作。

用户追加真实普通多层目录Windows→Mac作为R3.2A，14:51:37接收，14:53:20中途失败。唯一offer1796282661/request501367408/transfer9223372036854775809；累计257895914bytes，native104426ms；sequence398 category5/error0、399 category107/error3、400 UI state7/error3，native/facade dropped0。Python只读合并磁盘两份journal核该session1..411连续（内存已淘汰283不同于disk丢失）。CUA按固定app完整路径只读观察卡片“文件授权或格式校验失败”，无发送/取消等点击。没有cancel operation3/context_revoked，实例在线；不是error5超时或error4落盘终态。done==total是目录动态量，不证明整棵树完成。

对照最终main与MacFiles/CTR/Stream/Sink/Header源无差异；directorySink.feed/finish与CTR更新失败都可成为error3，原日志缺分支原因，暂不能唯一归因。4096条目（含root）/32层/255UTF8bytes单名/非法或重复header/未闭合EOF是需排除候选，不直接调限额或声称已确认根因。具体结果、31条失败数字证据及hash见reviews/task-013f2-r3-device-results.md与references/task-013f2-r3-progress.json。

已派Windows142#7370378486并汇总116#7370378857，补充142#7370437390。下一Windows owner只读核同offer发送终态、sourceError/系统码、关闭原因、匿名条目/深度/文件名长度摘要和现有R3.1目标hash；不重传真实目录或重启。下一Mac按证据确定具体分支、最小合成复现及修正。R3.2B兄弟junction实体和R3.3在线隐身仍NOT_RUN，先处理本失败。用户保留现场即可。无新CI/换包/发行，候选0.3.4。

本次实际命令包括gh api --paginate --slurp取142/116回执；Python合并journal/session/schema白名单、连续sequence及源/证据hash核验；pgrep/lsof/运行文件hash；CUA只读最终窗口。原工作区3项用户tests/files保持未stage，另建build/task13f2-r3-device/worktree，分支codex/task-013f2-r3-directory-failure基于精确最终main，当前仅整理资料，不把资料branch当已构建runtime。JSON/证据交叉检查和diff --check通过后上传，不增加双端CI开销。


### 任务143 Mac大目录生产修复与Windows144整合（2026-12-03）

已拉142#7370754270/7370862432/7371049273及Issue143：Windows匿名源53852项/2271699755bytes/深度16/最长名124bytes，R3.1现有目标全部size/hash及empty通过；反向仍FAIL且旧Windows ring累计覆盖4294，不能补造缺失的socket/取消记录。独立同程序旧main parser在child4096失败、修后root+4094/4095/4096/53852/60000全部通过。原现场枚举差2项边界保留，不称原日志已唯一锁定具体条目。

独立worktree基于最终main，fetch PR144精确b8a8c781739fa413e61b94f0b38a6fbf80148d1f并正常merge，仅其4文件；Mac静态接收review6165561970/COMMENTED正文ACCEPTED，Python语法检查通过，不代称执行Windows基线。整合分支codex/task-013f2-r3-directory-failure继续任务143Mac实现，最终一份汇总PR和一次双端CI；不为Windows中间步另跑CI。

Mac取消Stream/Producer目录4096项硬上限，uint64计数仅诊断；按活跃名称bytes+128、64MiB估算资源预算及正文1MiB队列保留有界内存，没有换成另一全树条目数上限。普通源root fd预统计递归FS并检查Stop/源变化，复用原认证FILE/FS；接收保留FS，动态announced仅内部，已知total不变；旧FS0目录保留unknown/done字节，两层host+Swift允许unknown而普通文件限制不放宽。known总量相等和root闭合分别核，目标rename前验证；取消/EOF/I/O清理保留。主动传输不再受120秒绝对时限，仅等待offer限时，正文仍10秒无I/O超时。错误13格式/路径、14EOF、15深度、16重名、18解密、19总量不符、20名称内存；category5记录实际code，数字日志不含用户路径/正文。深度32/64GiB/no-follow/重复/认证/offer防重放不变，Mac源symlink策略未扩张。详见reviews/large-directory-progress-macos.md。

实际本地：DirectoryLargeBoundaryTests同程序旧FAIL/新PASS；Stream临界及60000；真实原producer→sink54000个4bytes文件逐份data及216000bytes/兄弟嵌套4100；原CoreFileLane/Facade/Swift与独立oracle双向>5000文件，known FS65575/85554，base64/hex实际连续CTR，unknown部分接收/取消、EOF/上下文撤销/不覆盖及原图片/单文件回归。额外Sink wrong-total拒绝且无最终目录、known-total提交，host/Swiftunknown正反例。首次独立worktree完整套件缺cryptography，改既有绝对路径build/crypto-python/bin/python；早期unknown漏native host guard导致417超时已补，新增host测试局部变量重名编译错误已改，不删除断言。最终命令及结果见发布回执，不沿中途失败称全PASS。

最终顺序检查命令：LANTRANS_CRYPTO_PYTHON=/Users/max/Developer/LanTrans/build/crypto-python/bin/python bash tools/check-original-core-integration.sh（/tmp/lantrans-r3-large-complete.log），bash tools/check-original-core-window.sh（/tmp/lantrans-r3-large-window.log），bash tools/build-macos-original-core-app.sh default（/tmp/lantrans-r3-large-final-package.log），python3 tests/session/PackageTests.py "$PWD"（/tmp/lantrans-r3-large-final-package-check.log），git diff --check。旧边界证明/早期逐步检查另留本机，不将旧二进制检查冒称最终源码验证。当前用户运行包未替换，未发送真实目录或清缓存/发行，VERSION0.3.4不变，原工作区三项用户tests/files保持原hash且未stage。

下一owner Windows审阅端：按最终汇总PR/完整SHA审本Mac生产差异、FS/unknown/超限错误/源预统计和新增回归，反馈Issue143/汇总PR并抄142/116；与集中同SHA双端CI成功后，Mac固定双方同批包再派一次真实大目录复测。R3.2A历史FAIL保留，新真实大目录/R3.2B/R3.3仍NOT_RUN；不把合成回归扩大为实机PASS。

上述最终顺序命令链已全部exit0：完整原核integration（含新增大目录/unknown、旧单文件/四图片/context恢复），window+attachment-drafts、最终production app构建与PackageTests、diff --check均通过。最终本地无未修失败。新增旧实现边界证明FAIL/new PASS独立完成；三项原用户文件hash再次相等。当前等待最终上传SHA集中双端CI与Windows复审，不称现场真实大目录已修后PASS。

### PR145 macOS CI失败与大目录测试时序修正（2026-12-03）

精确4293369135acd3baacd3fd1abae607fac026fbdc / run47061066869：Windows144096401481 success；Mac144096400797在原核Swift loopback步骤失败，非编译失败。60000 parser、54000 producer→sink、原ABI/加密向量均通过；独立对端在Mac发出目录中read(size)提前EOF。旧harness在子进程已退出时未打印Swift输出，故原云端仅有EOF，不能直接声称已从旧日志证明唯一原因。

同PR仅修测试时序/诊断：大型5000项发送操作仍核固定85554total、完整内容/终态与root，等待改90秒（其他spin仍15秒）；总套件上界420秒。同步download期间独立peer后台每2秒发送原在线presence，finally停止/join，不影响接收阶段故意withdraw；Swift失败退出输出无论已退出/仍运行都保留，oracle报当前目录和已完成文件数。可选测试专用LANTRANS_TEST_DIRECTORY_HEADER_DELAY用于受控慢速对照，不进入生产包/身份/超时，不跳过任何字节或安全断言。

同生产archive、同新诊断oracle、每header延迟0.004秒对照：旧4293369 Swift测试二进制实际exit1并输出integration timeout，随后出现outgoing-hex-folder EOF/已完成1380文件；证明旧15秒等待本身可导致同类EOF，修正后同条件结果见回执。首次定向命令误指定不存在的新metadata文件导致fixture读取失败，改用既有完整套件生成的ui-file-metadata.jsonl后正常继续；不将该本机输入错误混称云端故障。未改生产实现/用户运行实例，不重传用户目录。下一只在本次最终测试修正SHA触发集中验证，旧失败保留，不将旧Windows成功借给新head。

最终受控慢速fixed测试exit0（/tmp/lantrans-pr145-slow-fixed.log），含加密目录base64/hex全部5000文件、固定FS/正文、取消/EOF/context恢复/四图片与原模型终态。原实现old负例exit1、修后fixed正例exit0已由脚本分别断言；Python语法与git diff --check通过。本补丁仅3个tests/session文件+handoff，不修改生产源或降低内容断言，无需重复生产打包；下一同PR145新SHA一次云端验证和Windows复审。

### PR145第二次云端诊断与生产小块合并（2026-12-03）

44870b883abf7cbde2bbc99672f0cda4dab281a0 / run47063874491：Windows144105782800 success；Mac144105783143又在loopback失败，新诊断已明确Swift caller446等待90秒超时（child -5），对端读到outgoing-base64-folder完成4522文件后EOF。这次不再只有泛化EOF；证明测试期限是直接退出机制，但90秒仍不足，不能声称前补丁已解决云端。旧失败完整保留。

进一步定位生产producer::next原来每次仅取原formatter的一次write：每文件header/小body各成一个tiny队列块，Engine每轮定时/加密/send带来大量调度，CI5000文件超过90秒。修复producer仅合并“已经排队”的连续块，最多32768bytes，不等待填满、不改变原始任何协议字节/条目/顺序/EOF，不改1MiB队列或正文统计；避免逐几字节调度。保留本轮90秒期限，不再继续调大。增加确定性预排至少128个file header后next必须>1024且<=32768的检查，旧one-chunk版本会失败；54000实际producer→sink和独立base64/hex逐字节回归继续验证分块变化不改变wire。

小块合并最终本地完整check-original-core-integration.sh通过（/tmp/lantrans-pr145-coalesce-integration.log，含确定性合并断言/54000实际落盘/两编码真实大目录/unknown和原单文件四图）；最终production build及PackageTests通过（/tmp/lantrans-pr145-coalesce-package{,-check}.log）。日志无Traceback/error且最终PASS标识已脚本核验，diff --check通过；未改90秒期限或任何内容/root校验，不替换用户实例。新完整SHA与集中CI在GitHub回执给出。


### PR146 Mac复审接收与集中验证（2026-12-03）

独立fetch和隔离worktree审最终d3379361c9a57b291b160b17ec2dd37023eefac5，相对f4ec0fcb1367fdba0bbae87e6efa5de9c02b4622仅9文件。目录Resolve+MakeDirHeader双层归零，普通file及FILE/FS总量保持；对象headerIsEntry保存当前头进入/返回状态，续发后正确跳转，header只加密一次，send0失败。强制1/3/7字节短写×明文/CTR实际SendDirFile与无短写基线逐字节/decoder一致；test宏仅reference目标，生产无运行开关。没有发现阻塞项，正式review正文ACCEPTED绑定该完整SHA。实际Windows构建结果依据7374341032，不称Mac本机执行Windows二进制。

本Mac对PR146精确test/header链接与其Mac生产源未变的既有production archive，以clang++ -Wall -Wextra -Werror实际运行DirectoryR4MetadataTests：size0目录/1208bytes合法文件完整树PASS，非零81920目录仍adapter ARGUMENT/Stream error13。两端真实producer固定capture独立Python验证PASS，bash -n及diff --check通过。新隔离worktree只追加本交接资料，原工作区三项用户tests/files保持不stage；用户失败实例及真实文件未重发/替换/清缓存。

无标签47079819179为skipped，不当成功；已在最终PR146给一次ci:full触发集中双端验证，无另行dispatch。运行号/最终结果及同批包以Issue143/PR146回执为准。下一Mac核完整head的双端全success，固定同批artifact/内部hash，派双方新READY后再真实目录测试；若CI失败先修对应失败，不把合成接收扩大为R4.1实体PASS。当前不自行合main/发行。

### R5收到全部正文后超时与气泡信息修正（2026-12-03）

用户撤回“成功”观察，明确Windows完成而Mac100%后超时、最终目录缺失。当前session4FAA9E03-7D45-4DA0-B751-9AB5F18109E7/offer1796296429/request22473438：done=total2271714410，native209/210 error5、UI211 state7，elapsed899659ms，丢弃0；1..277连续，无取消/context撤销。已备份build/task143-r5-device/failure/mac-session.jsonl；任务143#7376879066派Windows核同offer发送终态/complete_wait，不重传或清缓存。

静态确定Mac仅EOF调用sink.finish，Windows非空目录完成后complete_wait等接收端关闭，存在收尾互等；Windows recv>=0还把Mac超时close记作发送完成。旧数字日志没rootClosed不能单凭done==total补造现场目录闭合。Mac改完整rootClosed后校验总量/fsync/exclusive rename，真正成功才state5/close，不以字节齐替代root。正常独立oracle发送完整加密树后保持socket，要求Mac保存并主动close；原截断/取消/context/不覆盖不变。用户要求UI对齐Windows单位/布局，现自动B/KB/MB/GB/TB，状态+已传/固定总量+百分比；100%但state3待保存，失败不称完成，unknown不显示百分比。细节reviews/task143-r5-directory-finalize.md。

本次基于PR146精确head，分支codex/task143-r5-directory-finalize；原3项用户tests/files不stage。完整check-original-core-integration.sh已exit0（/tmp/lantrans-r5-finalize-integration.log），含本次保持连接/主动close与原单文件四图/上下文回归。旧core同一新oracle负例、UI模型/window及生产包最终结果见随后回执。未换用户实例、未发真实文件或发行，候选0.3.4。

最终负例/正例已完成：同一新保持连接oracle链接旧接收core实际exit1/caller409等待保存超时；新core完整integration exit0（/tmp/lantrans-r5-finalize-integration.log），明确核目标内容和对端观察Mac关闭。新增单位/100%待保存/100%失败不报已保存/unknown模型断言通过，window+attachment-drafts通过（/tmp/lantrans-r5-window.log），production app构建与PackageTests通过（/tmp/lantrans-r5-package.log），diff --check通过。已实际查看离线window.png，状态/大小分行且气泡宽度随内容。旧真实失败包不替换，等待同批审阅/CI后再测试。

### R6紧凑UI与Mac回发超时诊断（2026-12-03）

用户要求左栏缩20%、去底部诊断按钮、文件首行右端仅“取消”，次行状态·容量且百分比右端。独立本地分支codex/task143-r6-compact-transfer-ui基于147完整2929b34160c0b8c025cc9ab81dcb6f4ad899a192实现；sidebar176/208/240，标题适配窄栏，去发送/接收前缀，进度文字两行收紧/保留进度条与接收保存拒绝，unknown不造百分比，失败满字节不报保存。生产日志不因移除诊断按钮停用。

当前回发offer316930664/request1796321588/transfer1/context4，session7022DEC8-4B2C-4F14-8475-034B9E553048，实际旧runtime7514d42...，Mac发送done986533192/total2271714410，elapsed466129ms，native2344/2345 error5，UI2346 state7。已保存本机build/task143-r6-local/failure/mac-session.jsonl，保留磁盘1531..2375连续，本session早段已滚动不可补造完整无丢失；native/facade dropped0，memory_evicted不同于磁盘滚动。代码streaming已无120秒总时限，error5为10000ms无成功socket I/O，466秒非硬编码阈值。不能仅此归因Mac或Windows，发送producer等数据/源I/O与接收写盘背压尚无法由旧schema区分。不盲调大超时。

Windows同offer接收诊断任务已派143#7383603387/147#7383603826/116#7383604300，要求实际runtime/session/接收终态/写盘错误和超时阶段，真实路径留本机，不重传/重启或清缓存。下一Mac按同offer对端证据决定生产修复/细分诊断；UI本地完成不冒称超时已修。遵守新流程不触发CI、不合main。

实际检查：check-original-core-window.sh含输入/附件回归通过，ModelTests新增capacity与percent断言通过，build-macos-original-core-app.sh default及PackageTests通过，diff --check通过。已实际检查offline window.png，发现窄栏标题折行后缩小头部图标/字级修正，再渲染/打包核验。未替换正在运行的旧失败实例，未发送用户文件；最终UI源码与该旧进程hash不同，勿混作本轮传输证据。原工作区3用户tests/files不stage。

### R6双端证据交叉与超时前快照（2026-12-04）

接收Windows143#7383845431：同offer316930664/request1796321588，实际runtime855ec5bf.../session9ef86433-88c0-4a71-a712-3c6810a2ba22，接收986535782/2271714410，最后首recv2590后PeerClosed再失败。与Mac986533192差2590，符合部分output未整块计账；不能视为已证唯一原因。Windows保留约1.921秒、累计dropped74964，未出现写盘错误不能证明全程无停顿。Mac连续10秒无成功socket I/O主动关闭，466秒不是固定总上限。

Mac本地新增category203超时前快照，native/bridge/Swift白名单/磁盘重开导出均贯通。字段及边界见reviews/task143-r6-idle-timeout.md。只加观察，不改超时/协议/落盘保证。sidebar按用户后续要求加宽到200/232/264，LanTrans单行；其他紧凑UI保留。旧失败进程未换、未发用户文件、未CI/合并/发行。

实际命令与结果：bash tools/check-original-core-integration.sh的原生全套和模型PASS，首次新Swift测试编译因FileCard字段名及复杂表达式失败；修正为id并拆表达式，按脚本同一xcrun swiftc参数重编ui-integration成功。用LANTRANS_TEST_FILE_METADATA="$PWD/build/ipmsg-core/ui-file-metadata.jsonl" /Users/max/Developer/LanTrans/build/crypto-python/bin/python tests/session/OriginalCorePeerTests.py build/ipmsg-core/ui-integration最终exit0（/tmp/lantrans-r6-stall-peer.log），包含原目录/取消/恢复/四图及新增真实背压超时/日志断言。系统python缺cryptography，复用既有crypto-python，不新增依赖。初次oracle未更新终态集合导致wrapper失败，修正集合后完整重跑成功；32MiB固定暂停12秒不稳定触发，改128MiB+终态信号，不改生产超时。原生检查及首次编译记录/tmp/lantrans-r6-stall-integration.log保留，不把首次失败冒称全脚本通过。

最终合成快照idle11384/tickgap2/pending9684/offset23084/payload32768/producer0及0ms/writable0/flags5/dropped0，明确有数据但连接不可写，仅证明合成背压可触发该症状，不替代现场定位。bash tools/build-macos-original-core-app.sh candidate成功（/tmp/lantrans-r6-stall-app.log），codesign --verify --strict build/macos-original-core-app/LanTrans.app成功；未运行只针对default路径的PackageTests来冒称candidate包验收。git diff --check通过。

新交接TASK143-R6W::RECEIVER-STALL-DIAGNOSTICS已发143#7384415275/147#7384416183/116#7384417290。Windows下一owner本地补recv/Open/WriteFile/Flush/Close慢调用及当前阶段聚合，不删同步落盘保证、不用BodyStarted洪泛掩盖关键记录；先合成回归再回完整SHA。Mac核回执后再汇同一整合分支本地双端验证，才安排一次用户实测。用户当前无需换包/重传。当前代码仅本地分支，未push产品分支，避免旧PR工作流触发CI；不触碰原工作区3份用户tests/files。
### 用户更新：本地两轮实机验收与整批一次CI（2026-12-03）

用户明确要求GitHub作为代码管理与融合中心；双方各自分支本地编译/交互测试，允许直接读对方未合分支。每一小步不再触发全量云端，新增功能相关双端实机两轮通过后才整批融合，融合时只做一次CI。已更新AGENTS/development以及ci.yml：去掉pull_request监听和ci:full条件，仅main push/显式手动保留。未来agent不得恢复打标签逐提交CI，也不得因artifact没生成阻塞本地换包测试。

实际查询：main仍f4ec0fcb1367fdba0bbae87e6efa5de9c02b4622；PR147 head2929b34160c0b8c025cc9ab81dcb6f4ad899a192尚open，run47097813361已completed success，没有活动run需要取消。原三项用户tests/files不stage；本次独立main-based codex/local-first-workflow仅改流程/工作流，不混入147/146功能。YAML解析及触发条件断言、diff --check见回执；不跑产品全量。本次策略单独整合用skip-ci避免策略切换本身再消耗全量构建，之后功能批次main push照常一次。

当前功能下一步直接用已有147本地构建包验证目录保存修复与气泡单位/百分比，不能把已有CI success当真实目录成功；保留R5 FAIL。Windows收到新流程后本地编译对应分支、与Mac配合两轮，不再另开/排CI。正式融合待本批实机完成；不因此发布版本或自动清历史任务。

### R6I 接收Windows诊断并整合（2026-12-04）

Windows143#7385244023交付3c69a009f079b60bb61ae6a076123a9d13425ef9（parent147最终2929b34160c0b8c025cc9ab81dcb6f4ad899a192）。Mac逐一审13文件，无阻塞意见；Windows运行结果由其回执提供。新分支codex/task143-r6-integrated-diagnostics由Mac2b9552f出发，cherry-pick为0852db8，再合origin/main3162a69的流程规则为fe8ccbe；仅handoff尾部追加冲突，保留双方记录，无产品覆盖。13个Windows文件与原提交git diff --exit-code为0。

实际LANTRANS_CRYPTO_PYTHON=/Users/max/Developer/LanTrans/build/crypto-python/bin/python bash tools/check-original-core-integration.sh完整exit0（/tmp/lantrans-r6-integrated-check.log），含原生核心/Swift/独立目录/图片/聊天、背压超时与日志断言。新合成快照idle11377/tickgap2/pending9684/offset23084/payload32768/producer0/writable0/dropped0，不等于旧现场根因已修。Windows新Python AST及vcxproj XML在Mac仅语法核，不冒称Windows执行。候选包构建/严格签名及最终交接结果随后记录。

R6I-W交接见reviews/task143-r6-integration.md：Windows下一owner同整合HEAD本地构建/核验，再双方新DEVICE_READY，才用户一次Mac→Windows原目录到新目标取证。当前不换包/发真实目录/CI/main融合/关闭旧PR/发行；原工作区3份tests/files保持不stage。本批含待合146/147、UI及双端诊断，非单纯Windows13文件的PR。

### R6I 本次实机失败交叉与UI微调（2026-12-04）

新Windows150#7388688229与Mac同offer600562522/request1796323348。Mac本机build/task143-r6i-mac/failure保全两日志及session1..291，新sessionB7BECCB8-F7C4-49C9-979D-DB58FE3B98AB/runtime8523b0e1...，203seq195 idle11363/tickgap33/pending28717/offset4051/payload32768/producer0及0ms/writable0/flags5，done986254060/total2271714410，elapsed676117，随后5/107/UI7 error5。Windowsdone986258111差4051精确等output_offset，证实部分块记账差。发送侧有数据但连接不可写，不是本次producer空等；末次tick33ms不证明整段调度全正常。Windows26的单次写/Flush最大16ms、Close1485ms，不支持某次Flush卡10秒。连接持续不能成功写的底层原因尚未确定。

完整数字证据及新任务已发150#7388835158/143#7388835879/116#7388836528。Windows先核最大成功recv间隔/未插桩阶段可否从保全证据提取；不足再最小增量聚合。Mac继续查发送select/TCP队列可观察性，不改阈值/协议、不安排重发。旧R6I仍FAIL，未合main/CI。

用户本轮UI：取消恢复bordered/small系统按钮（保留hover/pressed/disabled语义），去文件气泡无接收动作时空HStack导致的多余底部间距；聊天头、消息区和输入区外边距统一20pt，气泡内边距仍上下12pt。左栏固定212.5pt，在当前2x截图约425px，标题单行。check-original-core-window.sh exit0（/tmp/lantrans-r6i-ui-refine.log），已实际查看window.png确认425px及可见取消按钮。生产候选本地构建结果见随后记录；当前失败运行实例保持，不自动换包丢现场，不动用户3份tests/files。

### R6J-W回执接收与Mac发送统计整合（2026-12-04）

接收Windows150#7389349244，完整a20fa905ac178b6def0e8649283d7f1ea956af92，parent2083e659e3cd3a97f478d09797d3e5806b785094。已审9文件，无阻塞意见；成功recv max tuple不被快读覆盖、首笔/正文边界/EOF区分、元数据阶段/未覆盖残差/错误聚合有测试。Windows八场景、branding/journal/ipdict结果由其本地回执提供，不称Mac执行。Git fetch失败HTTP2，改GitHub API按9个blob校验下载，完整保留Windows源码不二次改写。

Mac本地R6J-M实现select/send分类聚合、pending max、无正数send区间tickgap峰值及category203的TCP_CONNECTION_INFO窗口/含inflight缓存/重传/RTO快照，errno保持，unknown显式标记，字段数值且有界。原超时/协议/落盘规则不变。合同与限制见reviews/task143-r6j-mac-send.md。同整合包含上一轮用户UI本地e54bfda，未替换失败实例或重发用户目录。

首次bash tools/check-original-core-integration.sh在系统python缺cryptography处失败（/tmp/r6j-m-check.log），重跑使用LANTRANS_CRYPTO_PYTHON=/Users/max/Developer/LanTrans/build/crypto-python/bin/python，最终结果及包构建见GitHub交接回执。SendStats分类/合成120ms tickgap确定性断言、真实receiver暂停窗口/计数、5000小文件密集正常传输与磁盘重开字段断言均纳入检查；不伪称真实OS调度延迟注入或旧现场已修。仍无CI/main融合/发行，原3份用户tests/files不动。

### R6K-M 生产发送活性最小修正（2026-12-04）

正式接收Windows150#7391102818，独立Windows socket反例与Mac/本轮26/203相容。保留其40e77fb1e9f0a5bc72d06d5d328e63bfda711d0a的tests/slow_drain_counterexample.py原blob（API校验下载），不冒称在Mac执行Windows生产端。旧R6J现场FAIL不倒推TCP全程轨迹。

Mac发送阶段每250ms观察累计成功入队E减含inflight发送缓存Q的高水位推进，只有可证推进更新lastIO；首次/重复/窗口变化/重传/查询成功不刷新。unknown退回原I/O超时，已知新基线首笔也不刷新。10000ms及成功/落盘/取消/源检查/协议不变。新drain_updates/send_idle_max_ms落入原数字链。合同docs/reviews/task143-r6k-drain-progress.md。

实际LANTRANS_CRYPTO_PYTHON=/Users/max/Developer/LanTrans/build/crypto-python/bin/python bash tools/check-original-core-integration.sh完整exit0（/tmp/r6k-final.log）。生产runner真加密128MiB慢读16秒→恢复场景send_idle_max16045ms/drain_updates38/正文134217728精确完成；不是仅总运行超过10秒。停止接收场景仍category203/error5，idle11367ms/send_idle_max10118ms，证明初期2次缓存排空不能无限续命。原密集5000文件/取消/上下文恢复/四图/聊天回归PASS；新算术断言覆盖入队掩盖排空及unknown重建，新字段磁盘重开断言通过。早期检查因追加计数源码时主动中断（/tmp/r6k-integrated.log），随后对最终源码全脚本重跑，不冒称中断通过。生产候选构建/签名结果随后回执。当前旧失败实例未换/未重传，无CI/main融合/发行，原三用户tests/files保持不动。

### R6K实机成功及最终主题UI收口（2026-12-04）

用户明确报告本次完整传输成功、问题解决。Mac本机build/task143-r6k-device/success保全日志，runtimef78e2eb5.../session08F44409-7B63-48F4-A125-A4F507C4E84C，offer863447395/request1796332120，native349 category104及UI350 state4/error0，done=total2271714410。send_idle_max32155ms/drain_updates4180，现场跨过旧阈值仍成功；不是仅合成通过。用户接收成功反馈已接受；Windows终态与全树hash独立回执已请求143/150/116，尚未收到，不伪造严格hash核验。旧各失败日志保留。

用户最终UI：ChatWindow读取系统colorScheme，浅色气泡#E8F3FE配primary文字，深色#183E76配白字；进度百分比移到进度条右侧，其他行为不变。tests/session/WindowRender.swift仅离线fixture可--light指定浅色，产品不强制主题。bash tools/check-original-core-window.sh两次exit0（/tmp/r6k-final-ui.log、/tmp/r6k-two-theme.log），fixture window-render window-light.png --light exit0（/tmp/r6k-light.log）；已实际查看浅/深两张PNG，确认颜色/文字对比及进度右侧43%。bash tools/build-macos-original-core-app.sh candidate exit0（/tmp/r6k-theme-app.log）。UI不改传输代码，最后不重复全量网络回归/云端CI，不替换当前实机成功实例。

继续收口PR150到main后仅main push最终一次双端CI，不dispatch补一轮。最终UI提交/合并结果记录GitHub回执；475个Windows生产blob与已正式验收4b26eec相同。严格全树hash独立补证边界保留，不因此要求用户重传。原根工作区3项tests/files不stage、不发行；旧146/147源码承接核验后再处理，不关闭无关任务。


### Windows UI 0.4.2 / macOS adaptation handoff (2026-12-06)

User requested uploading the accepted Windows UI/material batch and dispatching macOS adaptation. Base main43b3581154857682e66e236c9833305b9438082d; VERSION0.4.2 reflects completed local increments, no extra bump for upload. Source scope, icon family map, screenshot and Mac acceptance instructions: docs/reviews/windows-ui-042-macos-handoff.md. Windows local build/UI/branding/package/decimal-carry/attachment metadata and legacy-folder checks passed; app/DLL/installer hashes and actual commands are recorded there. Runtime and private user paths/logs are excluded. Mac adaptation and same-source dual-device acceptance remain NOT_RUN; next owner=Mac. Read the independent PR branch directly; local-first review/development, then one combined integration/main CI after acceptance. No automatic merge, CloudBase publication, forced client swap or unrelated issue closure.

### MAC-UI-042-M Mac adaptation (2026-12-06)

Accepted Windows PR153 source8c1cbadb0d9d21a52678f7e770c44000cdcd4730; exact tree imported through GitHub API after git fetch timeout. Branch codex/macos-ui-042 reuses clean checkout, preserves three user tests/files edits in root worktree. VERSION0.4.2 retained. Approved SVG paths compiled to native vectors; composer Add family, content plain type family, directory metadata priority, bottom real status/time, contact refresh API with hidden suppression, native overlay scrollers and lazy contact rows implemented. No network/transfer policy change.

Full original-core integration PASS /tmp/ui042-integration.log; final hidden refresh PresenceTests standalone PASS /tmp/ui042-refresh.log; final window/composer/draft checks PASS /tmp/ui042-render-scales.log; 1x/light and 2x/dark/light fixtures actually rendered/viewed, saved docs/reviews/ui042-mac-*.png. Production candidate build /tmp/ui042-app.log and strict signature PASS, version0.4.2/hash0355bfa8f3f4f195063cba37b2a399a664fd1a0dab8e4b2ba0df1a2df669119a. Contract and remaining NOT_RUN in reviews/macos-ui-042-adaptation.md. User installed0.3.5 unchanged; no CI/main merge/CloudBase release. Next Windows reviews final source; then local same-source acceptance and controlled device UI checks. Persistent Mac history does not exist; do not claim history reopen PASS. Physical trackpad/hover/focus/scrollbar margin measurement NOT_RUN, not inferred from offline screenshots.


### MAC-UI-042-M 本地设置预览（2026-12-06）

按用户要求继续同分支本地适配，未上传、未合并、未跑云端CI，未替换 /Applications/LanTrans.app。保留上一轮联系人IP、聊天头和按钮间距调整。侧栏设置按钮改为四页弹窗：基本、通知、文件接收、其他；不含打印。基本通过 LT_ICCopyIdentity 读取真实身份，通过 LT_ICSetProfile 更新显示名称与在线广播，使用独立 UserDefaults JSON 保存设置并在启动时恢复名称。关闭窗口菜单栏驻留、菜单打开/退出、Dock重新打开及通知点击打开实现；显式退出仍走 prepareToQuit。

通知使用系统 UserNotifications，控制消息/传输提醒、会话展示方式、摘要和声音，用户可在设置页请求系统通知授权。不把权限拒绝/专注模式当成功显示。接收页默认目录与每次询问生效，仍手动接收、不覆盖；Mac 图片缩略图实际为内存16张/16MiB缓存，故不虚构Windows磁盘缓存目录，提供默认接收目录入口；网络设置入口替代Windows管理员防火墙修复。其他页清空本次会话（不删除文件/活动传输/草稿）、关于许可、退出、诊断沿现有导出入口。没有新增持久聊天历史。

实际执行：LANTRANS_CRYPTO_PYTHON=/Users/max/Developer/LanTrans/build/crypto-python/bin/python bash tools/check-original-core-integration.sh exit0，/tmp/ui042-settings-integration.log；包含隔离UserDefaults默认/序列化/UTF8/控制字符/相对路径/损坏设置回退测试及原回环聊天目录图片慢读回归。bash tools/check-original-core-window.sh exit0，/tmp/ui042-settings-window.log；bash tools/build-macos-original-core-app.sh candidate exit0，/tmp/ui042-settings-app.log；codesign --verify --deep --strict build/macos-original-core-app/LanTrans.app exit0。最终本地执行文件SHA256 ef2988d649990d81d1ca86ce05535316e515d4cbea2ba8c39ab3af263adf6b5c。

CUA已正常退出空闲旧预览并启动本次包，查看真实设备ID/既有名称及全部四页，发现系统TabView文字压缩后改为明确的分段页签并重新构建/启动，实际截图确认标题正常；当前停留基本页供用户查看。没有发送测试消息/文件或清空用户记录。通知授权/真实通知投递、后台关闭后的跨端收发及改名后的Windows可见性仍需本地交互验收，不把仅代码/构建检查写成这些实机PASS。根工作区三份用户tests/files保持不动。下一步由用户预览，本地完善后再与Windows集中收口。


### Mac 关闭窗口隐藏 Dock（2026-12-06，本地预览）

用户明确关闭叉叉后Dock不留运行图标、菜单栏继续运行并可唤出。Lifecycle关闭路径在保留原窗口/model/transport的同时orderOut并切换NSApplication activationPolicy accessory；菜单打开/通知点击恢复regular后显示原窗口。关闭收起选项关闭时恢复Dock再移除菜单项，显式退出行为保留。设置文字同步说明隐藏Dock。未操作用户固定在Dock的快捷方式。

bash tools/build-macos-original-core-app.sh candidate exit0 /tmp/ui042-dock-app.log。新增tests/session/MenuBarLifecycleTests.swift，生产Lifecycle定向编译执行exit0 /tmp/ui042-dock-test.log，验证关闭/菜单同动作恢复窗口、regular/accessory、相同model/窗口/草稿、transport未close、关闭驻留选项后正常退出条件。命令已纳入tools/check-original-core-window.sh，不重复网络全量或云端CI。实际当前包替换/预览见对话，系统菜单栏可见性和用户Dock固定项保留边界不混为进程退出。未上传/合并/替换Applications安装版。


### 用户确认菜单栏单色图标（2026-12-06）

用户逐次确认原图标轮廓的单色化：文档左侧断口、清除文件夹斜线凸出、箭头下移至48、气泡上移2.5单位（自身线宽），最终明确应用到托盘。assets/LanTrans-menubar.svg保留矢量稿，assets/LanTrans-menubar.png为透明54px三倍图；NSStatusItem按18pt加载并isTemplate，由系统处理深浅色。撤掉之前未经用户确认的SF双气泡替代图标。官方彩色ICO/Dock/app图标不变。build脚本复制专用资源；bash tools/build-macos-original-core-app.sh candidate exit0，/tmp/ui042-approved-tray.log；未替换Applications/未发行。


### MAC-UI-042-M 通知分流复审修复（2026-12-06）

接收Windows正式审阅6209280729，对c8ec836的唯一P2为mode1/2通知分流。与app/Program.cs NotifyPeer核对后抽出MacPreferences.notificationDecision：0仅系统横幅不唤出，1唤出会话且仅新消息额外横幅（传输无横幅），2会话+横幅；对应通知开关关闭两种动作均无。模式1传输若启用声音仍本地系统beep，不为声音额外发横幅。保持原0/1/2持久字段兼容，模式1标签明确新消息另有横幅，未改网络/传输/驻留逻辑。

定向ModelTests编译/执行exit0，/tmp/ui042-notification-policy.log：24组合（3模式×消息/传输×两个开关全组合），并跑现有模型断言；bash tools/check-original-core-window.sh exit0，/tmp/ui042-notification-window.log；bash tools/build-macos-original-core-app.sh candidate exit0，/tmp/ui042-notification-app.log；严格签名验证通过。未重跑全量原核/云端CI，未强换当前用户进程/发送文件。真实OS横幅投递权限/专注模式仍NOT_RUN。下一owner Windows按新SHA复审唯一P2，接收后再整合155→153→main最终一次CI。


### Mac 已确认彩色图标上传及主线CI编译入口修正（2026-12-06）

用户确认的Mac专用图标：原彩色文件夹/文档/气泡/箭头，白色底板，蓝色文件夹底部大圆角、气泡稍上移；不替换Windows官方七帧ICO或菜单栏单色图标。独立assets/LanTrans-macOS-approved.png保留确认稿；macos-icon.swift用原白底轮廓裁切生成外缘杂点并输出10尺寸/倍率图层，两个Mac构建入口显式传入新PNG。最终iconutil输出与本机已安装LanTrans-RoundedBlue.icns逐字cmp一致；实际提取安装包大/小图层查看确认新圆角。Spotlight旧图标缓存曾滞后；已移走36旧测试/备份app至Trash、索引只余/Applications，缓存备份并重建；不将缓存问题当素材未打包。安装版0.4.2未改设备身份或设置。

上传前检查发现main21d5f694eadb9a7359417fff27bfed40c53d40dc唯一CI47625680148：Windows success、Mac failure。失败在check-original-core-ui.sh独立adapter编译引用MacPreferences而未编入ChatModel。将MacPreferences定义原样移到所有adapter入口已有依赖SessionTransport.swift（Foundation），避免transport依赖UI模型；字段/默认值/JSON key/通知决策/校验均不变，不新增网络规则。不是声称旧CI通过。

本地bash tools/check-original-core-ui.sh exit0 /tmp/ui042-icon-ui-check.log（含candidate构建+独立adapter smoke）；bash tools/check-original-core-window.sh exit0 /tmp/ui042-icon-window-check.log（含composer/attachment/menu-bar lifecycle）；ModelTests定向编译运行exit0 /tmp/ui042-icon-model-check.log（含24通知组合/配置持久化）；两构建脚本bash -n与git diff --check通过。图标纯打包定向验证，不重复全量网络/双端CI；版本仍0.4.2。不提交output草图/编译产物；根用户三份tests/files保持。新分支基于最新main，仅以上Mac增量，Windows审阅后集中整合；未自动合并/发行。


### MAC-INBOX-01 后台接收候选（2026-12-14）

用户复现Windows拖2420MB目录提示不支持；Mac未选联系人只有UDP、无文件公告。沿用户确认规则改后台可接收与一次设备信任；只图片消息按原Windows50MiB/256MiB规则自动缓存，普通文件/目录手动保存，无逐附件弹确认。详情docs/tasks/background-receive.md。分支codex/background-receive基于main776ee40fc68094dd7df98176ef0f4d482d419e26，root三份用户tests/files不动。

改动复用原IP2验签/密钥/CTR/目录流和不覆盖保存；receive-only内部listener=-2不争抢发送listener，core InboxStart/Context/Command+UnselectFiles固定宽度/UTF8长度接口，目录内per-peer接收lane与UI独立。启动真实监听后公告，首次未知设备业务请求只保留有界报文并提示设备信任，已知Store pin重启自动激活。当前设备key变化仍按原Store冲突拒绝，未完成“换钥提示并显式重新信任”的产品入口；IP变化、多peer并发预算/停止/丢线及切换会话需要进一步定向/实机验证，不能将初版当全部完成。上线前还需审输出队列和资源预算，现仍沿128slots/4MiB总预算，最多2后台lane，容量不足不会放宽授权。

最终本地：LANTRANS_SKIP_NATIVE_BUILD=1 LANTRANS_CRYPTO_PYTHON=/Users/max/Developer/LanTrans/build/crypto-python/bin/python bash tools/check-background-receive.sh exit0 /tmp/inbox-final-background.log，原生库由同源码build-ipmsg-core预构建（日志/tmp/inbox-final-app.log），两进程同Store不选任何联系人、首次信任/重启不重复、图片缓存bytes、普通PNG后缀手动、Windows原目录流接收PASS；bash tools/check-original-core-window.sh exit0 /tmp/inbox-final-window.log；bash tools/build-macos-original-core-app.sh candidate exit0 /tmp/inbox-final-app.log；strict codesign exit0，候选执行文件c3446f75352a6320946a725c7e707d47da71f60b5dd113e8b5912152dcd6b1be。LANTRANS_CRYPTO_PYTHON=... bash tools/check-original-core-integration.sh完整exit0 /tmp/inbox-original-integration.log，覆盖旧checked目录图片/聊天/slowdrain；最后之后仅后台日志/独立lease微调，最终新后台与窗口重跑通过，不谎称最后微调后完整又跑一次。

过程失败保留：新测试临时目录未realpath导致Store拒绝，修正后启动PASS；目录测试oracle首用错误BODY key索引/目录root名称导致失败，改与原fixture相同后两轮PASS。窗口曾与native重编或源码编辑撞车触发input modified错误，最终源码冻结后串行重跑PASS；不将中断/失败当通过。

候选尚未安装替换/Applications用户0.4.2、尚未实机Windows跨端验收或升版/合main/CI/发行。下一Windows先审候选完整SHA与规则，再按实机操作卡准备合成图片/小普通文件/嵌套目录；Mac继续补多peer、信任拒绝/换钥/IP变更、会话切换的边界验证，满足后才给用户正式换包。功能发布前用build/bump-version.ps1集中一次升版，不手改VERSION。Mac无pwsh，当前0.4.2仅开发候选。


### MAC-INBOX-01 Windows首轮P1/P2修正（2026-12-14）

接收PR157 review6329711991/Issue158，afa8de8未获接受。修复队列预留收费和有序会话，详见tasks/background-receive.md末节。发现额外原provider fileKeysActive布尔单租约同样阻塞多通道，目录专用shared pinned lease最多3个（2收+1发）用计数释放；旧exclusive入口仍限制1，旧FileListenerTests合同通过。不改wire/密钥/加密/超时/落盘规则。新320项限仅后台启用，字节4MiB不变，普通未启用保持原128项；公告转换纳入所有inbox预留。

实际bash tools/check-ipmsg-core.sh exit0 /tmp/inbox-review-native.log，含新增同runtime两inbox/两个peer与outgoing双顺序创建/Stop释放/重prepare，原queue pressure和旧key exclusive测试；新增ModelTests定向编译/运行exit0 /tmp/inbox-review-model.log，F1/T2/F3+发/收交错顺序、peer过滤/date保留；LANTRANS_SKIP_NATIVE_BUILD=1 LANTRANS_CRYPTO_PYTHON=/Users/max/Developer/LanTrans/build/crypto-python/bin/python bash tools/check-background-receive.sh exit0 /tmp/inbox-review-background.log，先自动缓存/手动文件/目录保存，再同generation选联系人prepare、offer、cancel保留Inbox，首次/同pin重启两轮通过。测试对端改公告65920006（原fixture只够入站导致新增发送准备失败），没有弱化产品能力检查。原native测试首次暴露单租约，修复后全script通过，不掩盖失败。最终窗口/候选构建/签名结果见本PR交接，不称实际双发送者正文并发/最终UI实机测过。当前不换用户app/不合main/CI/升版/发行，版本仍开发候选0.4.2。下一Windows复审修正，再做未完成的并发/换钥/IP/切换边界及实机操作卡。


### MAC-INBOX-01 R3错误提示与接收切换验证（2026-12-14）

接收review6330015992：R2预算/租约与顺序修正已被确认，剩余P2是Inbox error不可见。恢复父窗口唯一inbox.error banner（entry循环之外，含关闭按钮/AX inbox-error），默认目录模式pending卡新增“选择其他位置”，不覆盖保护不变；新保存尝试清旧错，命令失败清无效savedURL，保留可重试pending。ModelTests覆盖目标已有文件内容不变/不发命令、失败completion提示/清目标、重试成功清错、kind23信任失败发布。

响应复审非阻塞建议增加timeline ID断言后，真发现同Date时间粒度造成跨来源排序回退；新ConversationClock用NSLock单调到达序号处理相同Date，既有Date/arrival更新不变。ID与日期均核F1/T2/F3/发/收顺序。

最终ModelTests定向编译运行exit0 /tmp/inbox-r3-model.log；LANTRANS_SKIP_NATIVE_BUILD=1 LANTRANS_CRYPTO_PYTHON=/Users/max/Developer/LanTrans/build/crypto-python/bin/python bash tools/check-background-receive.sh exit0 /tmp/inbox-r3-background.log（native未改沿R2）：两成功run同Store重启、不选联系人首次信任/图片缓存/普通文件/目录；普通文件TCP正文发1字节并hold，Swift确认state3后同generation选联系人、ready并写marker，服务端继续正文，exact落盘PASS，后续发送offer/cancelPASS。另两个negative run：新设备拒绝后重复报文不重弹/无业务交付/TCP，原已pin设备换key同样无业务交付/新信任弹窗/TCP。换钥仍拒绝，重新信任产品入口未实现，不冒称完成。

bash tools/check-original-core-window.sh exit0 /tmp/inbox-r3-window.log；window-render --inbox-error --light exit0 /tmp/inbox-r3-error-render.log，实际view_image检查build/ipmsg-core/inbox-error.png，顶部唯一橙色“目标已存在，请选择新位置”+关闭按钮可见；bash tools/build-macos-original-core-app.sh candidate exit0 /tmp/inbox-r3-app.log；strict codesign PASS；exeSHA256 c8832c8e6ac6586a34cfca0b1be3b5db0894138dd06cec7b98d47de4948b28d4。未重跑无关native/网络全量CI，root用户三dirty未动。

剩余明确NOT_RUN：两个peer并发完整正文/压力、peer IP变化与缓存/通道撤销恢复、换钥显式重新信任入口、最终实机Windows与Mac操作卡。R2测试只证通道共存不能替代双peer完整正文。本轮不换用户app、merge、升版或发行。下一Windows复审新P2/同Date tie修正和新验证，Mac再补未完边界后才给真机候选。


### MAC-INBOX-01 R4 设备端点恢复与双peer正文（2026-12-14）

已拉取Windows三轮review6330197985，接受范围为6980ee98876e90a5e23a374d746b0f6b0f60c3f4的静态修正，不等于最终实机验收。沿用户本轮意见，继续使用现有LT3稳定设备标识+Store pin，不按名称/IP/MAC授予信任。修复已认证peer换端点后旧lane一直占用记录、持续BUSY而无法恢复：撤销旧文件/聊天lane、待授权包、旧ticket与旧发现端点，接收新发现后用原pin重新认证。来自其他端点的EXIT不撤销当前设备。wire、Store pin及加密格式不变；新发现仅能撤销旧授权，不给新端点业务授权。

最终实际命令与结果：
- bash tools/check-ipmsg-core.sh exit0，/tmp/inbox-r4-native-final.log。含旧C/Swift ABI、预算/租约、原目录流/sink、实际Windows向量、新IPv4注入迁移回归。新源127.0.0.2经过生产routePacket，旧context命令拒绝/旧源key回答拒绝/同pin新ticket与context成功；未配置IP alias或谎称真实换IP套接字。
- LANTRANS_SKIP_NATIVE_BUILD=1 LANTRANS_CRYPTO_PYTHON=/Users/max/Developer/LanTrans/build/crypto-python/bin/python bash tools/check-background-receive.sh exit0，/tmp/inbox-r4-background-final.log。旧四进程测试（首次/同Store重启/拒绝/换key拒绝）全部通过；新增两个独立身份/RSA对端，在真实TCP均发1byte后hold，Swift确认两张state3卡后共同继续正文，两个图片落盘exact bytes。同runtime无选择联系人，其中一个peer换UDP/TCP端口，保持key/身份，未弹新信任，普通文件手动保存exact bytes，Stop正常完成。此为真实端口变化，非真实IPv4变化。
- bash tools/build-macos-original-core-app.sh candidate exit0，/tmp/inbox-r4-app-final.log；codesign --verify --deep --strict build/macos-original-core-app/LanTrans.app exit0。执行文件SHA256=61f3ae3b10a15abcb97dabcbc8289d1d1a51eeb5e108505bf3cfd068bd40a289。Python py_compile、bash -n、git diff --check均通过。UI/模型未改，本轮不重复R3窗口测试；未运行Windows本地基线或云端CI。

过程失败保留：最初完整原生回归停在旧DiscoveryPump Capability snapshot断言，该用例假设端点变化后保留旧授权；现按新行为核旧snapshot NOT_READY、旧key源拒绝、新发现/同pin新ticket后恢复。调整测试没有放宽产品授权。最初真实socket实验绑定127.0.0.2得到errno49，最终改真实端口迁移，并另以生产路由注入覆盖IPv4，不把初次失败称PASS。最终又全跑原生与后台套件成功。

候选保持0.4.2，不覆盖/Applications、不合main/CI/发行，根目录三份用户tests/files不动。下一owner Windows审阅端：复审R4完整SHA的native端点撤销/恢复、旧源/错EXIT检查和新测试，反馈至PR157和Issue158；接收后Mac继续完成换key显式重新信任产品入口及定向验证，再给双方同版本实机卡。实际跨网卡IP变化、最终实体Windows/Mac图片/普通文件/嵌套目录和物理UI仍NOT_RUN；并发测试证明两份有限合成正文，不声称大目录/长时压力或迁移中断续传通过。当前用户无需重发大目录。


### MAC-INBOX-01 R4 真机准备（2026-12-14）

已拉取Windows review6330507601及Issue158回执7698833766，完整6f0c5730d44911557d3151b1dfd561e855297a35在R4范围ACCEPTED，无新阻塞。用户已确认双端同网可配合，因此将正常同密钥后台接收真机测试提前进行，与未完成的换key入口分开记录；不是把剩余功能当已完成。新操作卡docs/tasks/background-receive-device-test.md，标识R4-DEVICE-01。
CUA观察旧PID33477无活动传输卡，正常CmdQ并观察退出，再按完整路径启动已审候选，窗口未选联系人；实际PID62798，lsof核唯一TCP LISTEN/UDP2425，候选exe hash仍61f3ae3b10a15abcb97dabcbc8289d1d1a51eeb5e108505bf3cfd068bd40a289。无测试消息/文件发送、未点设备信任，/Applications未覆盖。等待Windows本轮READY（可复用已验收Windows包，报source/runtime和样本），后由用户按三轮操作卡测试。不沿用旧IP/READY；本卡全部结果尚NOT_RUN。


### MAC-INBOX-01 R5 首位来信自动打开/其他人未读（2026-12-14）

用户实机反馈R4文字/图片均成功，Mac CUA观察原候选窗口的文字及图片已保存/预览，记录为交互实测通过，不冒称独立hash/普通文件/目录通过。用户最终明确：首页第一位发来内容的人自动成为当前对话；已有对话时其他peer仅联系人右侧数字提醒，用户选择后显示并清未读。首页不混排消息。

实现BackgroundInbox对新认证文字/新附件卡发onIncoming(peer)，ChatModel按精确稳定peer ID选择在线发现行，同generation connectContact不重启网络/不额外信任。若发现快照延后，排队第一peer并在kind12到达重试；已有选择/草稿/文件任务不自动抢走。非当前peer每项+1，进度和终态更新不重复计数，最多32peer、每peer999，视图99+。selectContact草稿guard前不清未读；已进入目标行时清计数。未改native/wire/Windows/Store/key/缓存规则。

实际最终：ModelTests使用tools/check-original-core-integration.sh中原swiftc定向编译命令后执行build/ipmsg-core/model-contact-tests exit0 /tmp/inbox-r5-model-final.log，覆盖同名不同ID、快照晚到、首条文字/附件、旧generation忽略、不抢当前聊天/草稿、同附件pending/progress只记一次、草稿阻止切换不清未读、正常选择清计数/不disconnect。LANTRANS_SKIP_NATIVE_BUILD=1 LANTRANS_CRYPTO_PYTHON=/Users/max/Developer/LanTrans/build/crypto-python/bin/python bash tools/check-background-receive.sh exit0 /tmp/inbox-r5-background-final.log：先前四进程全通过，首次认证附件自动打开正确peer并ready；两独立peer真实并发完整正文核bytes且选中第一人/第二人计数1不被进度重复、端口变化后保持选择。bash tools/check-original-core-window.sh exit0 /tmp/inbox-r5-window.log（composer、drafts、menu-bar）；额外build/ipmsg-core/window-render build/ipmsg-core/inbox-unread.png --unread --light exit0 /tmp/inbox-r5-unread-render.log，实际view_image确认联系人“设计工作站”右侧数字2、当前仍为Windows资料电脑、内容未混排。

bash tools/build-macos-original-core-app.sh candidate exit0 /tmp/inbox-r5-app.log；codesign --verify --deep --strict exit0；exeSHA256 520219ecebd728ea9b74210e402dd6eb504b1104c25253e3a4d673f90c666a96。UI/模型改动不重复原生全套或云CI。最终源码通过git diff --check。

CUA确认旧候选只有已保存图片/文字且无活动传输，正常CmdQ退出（getAXState返回App quit，随后ps确认无LanTrans）。构建后CUA启动新候选，窗口停在首页未选联系人；实际PID63671，ps核完整build路径，lsof核唯一TCP LISTEN/UDP2425。不覆盖/Applications。新交互实机尚待用户首条来信验证；如无第二实体设备，未读多peer真机记NOT_RUN，不能拿回环代替。换key入口仍未完成，不合main/发行/CI，root用户三份tests/files未动。下一Windows复审本轮Swift/UI与测试；用户可在已打开的候选从Windows发送一条文字/图片，检查无需点Mac联系人即显示正确发送人。普通文件/目录矩阵后续继续用新卡。


### MAC-INBOX-01 R6: failed automatic selection (2026-12-14)

User requested the Mac-side fix after review reproduced P2. R5 physical text/image/first-sender navigation remain user-PASS. Subsequent inbox-r4.txt, tree/root.txt and tree/nested/child.txt all matched the Windows READY7699253867 SHA256 values on Mac disk; empty/ was empty and the nested structure matched. Finder .DS_Store was retained and excluded from business-tree comparison; see Issue158 comment7700204975. This does not establish large-folder, real-IP-change, or second-physical-peer acceptance.

R6 changes ChatModel and ModelTests only: do not clear unread at selection request or successful completion; clear after the matching kind2 identity is displayed. Pending selection continues to accrue unread. Failure restores browsing/no selection and retains counts; suppress automatic retries until the user clicks a contact (or starts a new runtime). UUID + original generation and lifecycle checks reject outdated completions; disconnect/start invalidate the request. Browse-time/mismatched identity events are ignored. No native/wire/key/pin/cache/Windows/version edits.

Actual validation: the original swiftc ModelTests command from tools/check-original-core-integration.sh compiled and ran build/ipmsg-core/model-contact-tests, exit0 /tmp/inbox-r6-model.log. New assertions cover first failure retaining count1/home, second item count2 without a retry loop, late identity on home not clearing it, manual retry success retaining count2 until kind2, old success/failure/wrong-generation callbacks not changing the newer selection, and an old peer identity not replacing the selected peer. Existing successful routing/draft/timeline/settings tests also passed.

LANTRANS_SKIP_NATIVE_BUILD=1 LANTRANS_CRYPTO_PYTHON=/Users/max/Developer/LanTrans/build/crypto-python/bin/python bash tools/check-background-receive.sh exit0 /tmp/inbox-r6-background.log (four existing processes, first sender auto-opens, second peer unread, full concurrent encrypted bodies/exact disk bytes and endpoint-port recovery). bash tools/check-original-core-window.sh exit0 /tmp/inbox-r6-window.log (window/composer, attachment drafts, menu-bar lifecycle). git diff --check passed. No unrelated full native or cloud CI repeat.

To preserve the running R5 candidate PID63671, generated build/build-inbox-r6-app.sh from the existing build script with ONLY candidate output changed to build/macos-original-core-app-r6. bash build/build-inbox-r6-app.sh candidate exit0 /tmp/inbox-r6-app.log; codesign --verify --deep --strict build/macos-original-core-app-r6/LanTrans.app exit0. Executable SHA256 accbd685cafbcfafd7901f5399b21fe636816513b5dcb57d575c6eb108658716. This script/app are generated, not staged. No installed or running app replacement. Next owner Windows reviews the new complete SHA and failure/retry/callback isolation; user need not manufacture a failure or resend files. Explicit changed-key re-trust remains separate unfinished work. No merge/version bump/release/CI. Root worktree's three user tests/files edits remain untouched.


### Mac CI type-check fix (2026-12-15)

Run49373115993 later acquired hosted runner1000000587 on retry: job151983869997 ran using Xcode16.4. Native/core checks passed. Application compilation failed at macos/LanTransApp.swift:123: compiler unable to type-check the expression in reasonable time. This is a real compilation failure, distinct from attempt1 with runner_id0/no steps and capacity cancellation. Earlier cancellation reports described the then-current attempt only.

Fix: extract unchanged sidebar and conversation expressions into separate opaque View properties; body composes them in the same HSplitView. All modifiers/state/handlers/layout stay at their original scope. No authentication, transport, Windows or VERSION change. Rebuild-only fix, no version bump.

Local Xcode27.2: bash tools/check-original-core-window.sh exit0 /tmp/ci-typecheck-fix-window.log (window/composer/drafts/menu-bar); generated build/typecheck-fix-app.sh runs original candidate build with output only redirected to build/macos-typecheck-fix, exit0 /tmp/ci-typecheck-fix-build.log; strict codesign PASS. Executable SHA256 16f37f13301adcbbbc260493b7ed0b01c8b6156b21387c3df54aff7496a58eb7. User installed/running app not replaced. Local source checked against current main before publishing. git diff --check passed.

Xcode16.4 is not installed locally; cloud reproduction of the corrected source remains NOT_RUN. Windows reviewer next checks pure View extraction, then final integration/cloud check confirms the older compiler. Do not rerun the old SHA expecting a code fix; failure recovery requires this new source. Issue158 tracks outcome.


### HISTORY H1 (2026-12-15)

Task163, first of two user-approved stages. H1 is runtime-memory history only; H2 restart persistence is NOT implemented. No disk message history is introduced here.

Separate viewedContact/displayedContact from the authenticated network contact. Selecting a discovered offline row displays its history and makes no connect/trust/restart call. Online selection shows cached history immediately while connection preparation follows the existing path; a failed connection no longer hides the chosen history. Do not claim this changes the unknown-device trust contract. Draft-switch protection remains: nonempty draft requires clearing/sending before selecting another person; per-peer drafts are not implemented.

Completed text/files are remembered per peer; viewed rows are retained offline when presence entries disappear (up to512 rows). Up to32 peer snapshots and100 file cards per snapshot; existing message limits remain. New files/context reuse cannot overwrite historical display identities: snapshots have history keys, no live binding; historical fileAction is refused. File context withdrawal archives current cards before clearing live lanes. Incoming Inbox data remains owned independently. Viewing another history does not grant send authority; send/source capture require the displayed authenticated online peer. Current transfer lock can prevent reconnecting another peer but does not disable navigation itself. Existing drafts still protect against accidental cross-peer send.

Offline pending cards cannot save/cancel as a live transfer, while completed Inbox images/paths remain viewable. Missing saved local file reports that it was removed. No native/wire/key/pin/Windows edits. Data model memory snapshots do not provide cross-restart history or arbitrary outgoing-image thumbnail retention; H2 must define/reload saved references. Clearing current history does not delete received files.

Local validation: targeted ModelTests compile/run exit0 /tmp/history-step1-model-final.log; new assertions cover offline navigation no connect/trust/restart, A/B history isolation, third-party arrival unread while offline viewing, missing presence retained offline, failed connection leaves history, file-context replacement retaining completed cards, reused transferID distinct display key and refused historical action. Initial old selection assertions needed updating because a displayed history can be read before authentication; a new context test initially injected identity while browsing after a failed connection, correctly refused by production guard, then corrected to reselect/reconnect. No guard weakened to pass that test.

LANTRANS_SKIP_NATIVE_BUILD=1 LANTRANS_CRYPTO_PYTHON=/Users/max/Developer/LanTrans/build/crypto-python/bin/python bash tools/check-background-receive.sh exit0 /tmp/history-step1-background-final.log; prior positive/negative and concurrent exact-body cases passed. bash tools/check-original-core-window.sh exit0 /tmp/history-step1-window-final.log (window/composer/drafts/menu-bar). Additional window-render --offline-history --light exit0 /tmp/history-step1-offline-render.log; fixture verifies an offline selected row with messages and disabled new send. Screenshot review exposed an active legacy file card still showing transfer controls; corrected displayedFiles offline mapping to interrupted/read-only and re-rendered. Generated build/history-step1-app.sh redirects only candidate output to build/macos-history-step1, actual candidate build /tmp/history-step1-build-final.log exit0; strict codesign PASS. Executable SHA256 9a45c2b3525e1624136d6f48dd49578b3938a2302aa2ecdb278fcc8b7898e970. User app not replaced, no physical H1 test yet.

Preceding compile fix main3c178e63b5e6ec52fed2dd03aa50de2dd6f53194 has final run49392637576 BOTH Windows and macOS success. It does NOT validate this new H1 branch. No intermediate cloud CI or version bump. After H1 review/device checkpoint, H2 adds bounded persisted records without any key/context/ticket authority, atomic storage/recovery and restart tests; version once at accepted functional release. Next Windows reviews UI/model event routing and legacy action guards; feedback Task163/this PR. Mac then coordinates one offline/hidden-history device check before H2. Root user three tests/files modifications remain untouched.


### HISTORY H2 (2026-12-15)

Task163 / PR164 second stage. User explicitly reported H1 offline/hidden history test passed after installation (source882a187858902f59a9021ed67c65df9e246bf436, exe f4b0456ca570c0973fdc924890ab10b0459c8a0b4dea13a7c07efcfb0a3e58c1). H1 USER-PASS does not validate H2 restart persistence. Installed H1 remains untouched.

Production scene opts into Application Support/LanTrans/History/conversations-v1.json. Other models/tests default to no history store, avoiding production data in automated checks. A 300ms debounced subscription saves presentation records; quit/shutdown flush before closing. Main-thread local JSON IO is bounded by8MiB/500 total records/100 file records/32 peers, trimming oldest data to fit. Records contain text/dates/direction/display name, file status/size/type and completed local paths, never Store pins/keys/tickets/context or runtime generation. Directory0700/file0600, atomic Data.write, regular-file/symlink and size/schema/record validation. No encryption at rest is claimed. Diagnostics retain their numeric-only contract.

Restored devices are offline until discovery observes them. Text uses preserved date/stable storage ID. Files have no live binding, generation0, historical display identity; pending transfers are stored interrupted. Historical save/cancel cannot invoke transport. Saved image references may reload bounded thumbnails through the existing validator; missing local files remain historical references and UI reports removed file. Outgoing historical file cards keep outgoing alignment. Received regular files now preserve local saved paths as well as image paths. Clear current conversation removes its persisted text/completed records without deleting received files or cancelling active transfers.

Corrupt/future-schema/symlink input imports nothing and prevents automatic overwrite. Error banner exposes explicit rebuild: user confirmation retains the old regular file under a UUID unreadable backup and creates a new store from current visible records. No automatic data discard. Writes failing are visible; if the failure is a writable/path condition rather than corrupt-read protection, automatic subsequent saves retry. The rebuild action only operates when loading previously disabled writes. Backups are not automatically deleted and the snapshot store has a single current schema.

Actual tests:
- ModelTests compiled by original-core swiftc command and executed exit0 /tmp/history-h2-model-final.log. Isolated temp store: automatic save; three model reconstructions preserve stable IDs/counts, selected historical text and completed/pending records; peers offline/no file authority; saved path restored, missing file tolerated; clear removes only current peer history; mode0600; unknown schema/corrupt bytes preserved; symlink rejected; explicit rebuild preserves exact corrupt backup; write error visible. Existing H1 and all prior model checks pass. Clear test initially used a non-background FakeClient which correctly refused offline navigation; fixed fixture to match production background mode, no production guard weakened.
- bash tools/check-history-persistence.sh exit0 /tmp/history-h2-process-final.log: actual writer process then two separate reader processes with isolated JSON, no native network startup. Each reader verifies offline restored history and interrupted card with no network/trust call or bound transfer authority.
- Existing background suite exit0 /tmp/history-h2-background.log, four positive/negative processes and two independent encrypted TCP bodies/exact disk data/port recovery. Final changes after that run only added local corruption-rebuild UI and tests, not routing/protocol.
- bash tools/check-original-core-window.sh exit0 /tmp/history-h2-window-final.log (composer/render, drafts, menu-bar). Generated original app build with candidate output only redirected to build/macos-history-h2, exit0 /tmp/history-h2-build-final.log; strict codesign passed; exe SHA256 46147c7b4c84a845e98dc88fc44d0abe21a39add4e3198af7476168d69a3fb82. Version0.4.3 development candidate, no new release bump yet. Functional release must use repository bump script once after accepted batch. git diff --check passed.

NOT_RUN: user physical restart acceptance, cloud build of H1/H2, dedicated concurrent-process writers to one real history store, and broad malformed-record/property fuzzing. Only production single-model writer is intended; existing single instance/network port model remains. No quota-pressure benchmark claimed. Physical H1 reception data is not retroactively migrated from its in-memory process; H2 will first store newly observed/recovered records after its own installation.

Next Windows reviewer: review serialization bounds/schema, stable IDs, snapshot vs live authority, error/clear/rebuild paths and UI; reply Task163/PR164 fullSHA with acceptance/blockers. Mac addresses findings then installs one fixed candidate at user request for send/receive→quit Mac→Windows offline→reopen/view without connection test. No intermediate cloud CI, main merge, installer replacement or real user-history read/write performed by this change's automated checks. Root user three tests/files remain untouched.


### H2 保存失败恢复修正（2026-12-15）

独立复核发现普通写入失败也显示重建按钮，但 rebuildHistoryStorage 的保护条件使其无效。现仅不可读取历史显示确认重建；普通写入失败显示“重试保存”。目标内容相同时也执行权限校正并清除已恢复的旧错误，避免错误横幅一直残留。损坏文件保留/确认备份规则不变。

实际验证：定向 swiftc ModelTests 编译并运行 exit0，/tmp/history-h2-retry-model.log，新增目的地恢复后内容相同仍清错误、0644修正0600及坏文件/写失败恢复入口区分。首次编译受系统模块缓存沙箱限制，旧二进制输出未计作本次成功；指定 build/history-module-cache 后重新编译运行通过。bash tools/check-history-persistence.sh exit0（/tmp/history-h2-retry-process.log），独立写进程与两次读进程；bash tools/check-original-core-window.sh exit0（/tmp/history-h2-retry-window.log）；bash build/history-h2-app.sh candidate exit0（/tmp/history-h2-retry-build.log），strict codesign与git diff --check通过。候选v0.4.3 exe SHA256 2a4c2b75e23cbe6ecebfa09b0e34849e8789de279b33ed1b7bc604189d33e118。未替换已安装H1，H2实机重启/云端检查仍NOT_RUN。

本轮实时读取PR164正式reviews、行内comments与Issue163/PR164会话均无Windows新增审阅，不能冒称已接收。下一owner Windows审阅最终增量，反馈完整SHA与ACCEPTED/阻塞；随后Mac安排用户重启历史实测，再按整批规则融合与一次双端CI。


### H2 P2：正常退出保留历史联系人名称（2026-12-15）

已接收Windows正式review6342695791，审阅a4c6e3688f832011597077f2d5ab441b865ae27c，结论CHANGES_REQUESTED。确认prepareToQuit首次保存后，kind10清discoveredContacts，shutdown再次保存导致非当前文字peer名称退化。ConversationSnapshot现独立保留展示名称，恢复时从HistoryRecord.name装入；保存优先当前认证contact名称，其次snapshot，再退到发现名称。快照仍有32peer上限；仅展示元数据，不保留网络授权或改变离线动作保护。

新增ModelTests覆盖两位不同名称的纯文字peer，选B后prepareToQuit→disconnect→匹配kind10→shutdown，再离线重建核A/B名称和完整文字；恢复历史→仅browse无网络contact→再次正常退出重开也核两名两份文字，且无connect/trust和离线发送能力。先用相同新增测试和还原的旧名称实现编译，实际在ModelTests.swift:247名称断言失败（进程-5，/tmp/history-h2-names-before.log）；修复后定向swiftc编译/执行exit0（/tmp/history-h2-names-model.log）。初次新测试packet写成UInt64编译报错，已按API UInt32更正后重新编译运行，旧二进制未计通过。

bash tools/check-history-persistence.sh exit0 /tmp/history-h2-names-process.log（独立写进程+两次读进程）；bash build/history-h2-app.sh candidate exit0 /tmp/history-h2-names-build.log；strict codesign、git diff --check通过。本轮仅模型和测试增量，不重复此前已过的未变更窗口/网络全套。v0.4.3候选exe SHA256 60310c954b5565a48757b6e8f0220cebaf152cac2a1194800d13fccabfd3bcb7。已安装H1未替换。H2实体重启/最终双端CI仍NOT_RUN，未合并/升版/发行。

下一Windows按最终SHA复审本P2修复及完整退出用例，在任务163和PR164回复ACCEPTED或阻塞。接收后Mac换H2包，用户检查正常退出重开且Windows离线时的名称、文字、图片和完成附件，旧传输不恢复；实体通过后整批融合并仅最终一次双端CI。


# H2-DEVICE-01 用户实机验收结果（2026-12-15）

源码 f201be433dfdc0c20c46b64e5cf852f14d5c9481；Windows静态复审6342777699 ACCEPTED。候选0.4.3，exeSHA256 60310c954b5565a48757b6e8f0220cebaf152cac2a1194800d13fccabfd3bcb7；本轮指定入口build/h2-acceptance/LanTrans.app。

用户对已派步骤明确反馈“1–5通过”：正常退出旧版并打开本轮候选；Windows发送新文字、图片、小文件，Mac确认图片及文件保存；Windows退出，Mac正常退出重开后保留联系人原名称/离线可选、文字/图片/完成附件记录、不可离线发送且旧传输不恢复；Windows继续离线，Mac再次正常退出重开后仍正常。按USER-PASS记录，不冒称我方独立观测所有点击或核过实机正文hash。

可选移动本轮小文件后的缺失提示、第二实体联系人历史分离均未收到结果，记NOT_RUN。坏文件/明确重建/无授权恢复/多peer隔离已有定向自动检查，不扩大为这些可选实体项通过。旧H1进程内消息不声称已迁移。

Windows复审指出的证据表述纠正：ModelTests原a/b都名为same name；新增正常退出用例能验证两个稳定ID的名称不会退化成通用名，但不能声称两个不同名称交叉分离已通过。此前文档中的不同名称描述应按此更正。该非阻塞项未改变已审runtime，静态P2已接收。

H1运行内离线历史与H2跨重启历史的主要验收均完成。下一整批融合main，只由该次main push运行一次双端CI；最终CI结果在任务163/PR164续报。当前记录时CI尚NOT_RUN。本次源码融合不等同正式发行，保持现有VERSION0.4.3；正式功能发行依既定脚本统一升版一次。用户根三份tests/files修改不动，不清真实历史/Store或用户接收文件。
