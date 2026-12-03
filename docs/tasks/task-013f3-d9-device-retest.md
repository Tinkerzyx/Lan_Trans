# 13F3-D9 同批日志与能力修复单文件实测

当前：用户已现场完成双向基本文件传输，Mac真实界面及日志确认发送1874bytes、保存1948bytes，均error0；不再等待首次信任或重复发送。Windows收尾日志及两端文件hash对照待补。实际样本与原gui900不同；详见[结果回执](../reviews/task-013f3-d9-device-results.md)，下文早期READY/信任等待状态仅为过程记录。

标识 `Tinkerzyx/Lan_Trans::13F3-D9::ONE-FILE-RETEST`，Issue116/127，代码PR128。运行完整a0704c63a078da9caefbca19bb38cf3174d801b4已Mac正式接收review6148403677。成功CI46846280269 attempt2 Windows143351622022/Mac143351619861全steps success；attempt1 Windows成功/Mac取消历史保留。checkout dd4826e905f455a9bfaee6dde56b47dc8bb8506c与已审head同tree99f7f6f082eea12f8fd076e5d3d3eea2d08c8d5e。不可使用旧候选/旧实例READY；版本仍0.3.4，只看版本不够。

材料bytes/hash/artifact见../references/task-013f3-d9-retest.json。Mac新app `build/task13f3-d9-ci/mac-extracted/LanTrans.app`，实际exe3177920/hash ca7a8d15913ff85875ac4458f1d3392a2a28134ce5e86092e37d10c7f21e77b9；Windows GUI artifact15587766665，EXE4275200/hash67ec3bc431a6e2e887d7ed9a87b752313bf8a832c6a0d231f423de5c3411be62；Mac artifact15588911930。

## D9.1 准备与实例

用户本轮要求布置并推进新包测试，正常换本批客户端和传一次合成样本已授权，不反复询问许可。Mac负责正常退出旧实例、核2425释放，从固定app启动、核新PID/path/hash/唯一TCP UDP2425；Windows agent独立核同批artifact和所有6样本，准备全新空receive-once，正常换固定新EXE，回本轮IPv4/实例/空目录/日志READY。禁止清pin/cache或用重启掩盖失败。连接后只沿正常指纹确认流程，新的信任提示按当次用户确认执行。

Mac先读取诊断B并保存本地记录（已有跨启动历史不能混当本轮），标注新runtime hash/session/sequence和当前阶段。Windows同样取本轮session和日志基线。日志存在丢弃计数则如实保留，不能用“缺阶段”证明没发生。双方在一次操作前都能即时配合，不让Windows等待用户中转指令。

## D9.2 只做一份样本

唯一源文件Mac `build/task13f3-d9-ci/single-test/send/gui-900.json`，900 bytes/SHA256 c031d3cbdc37699d7c6765bd4bba658b3b41611b5681243b9e742a67123a2508。Windows目标为本轮新空 `work/receive-once/gui-900.json`，不覆盖旧目标，不用用户profiles/zip/dmg。

发 `Tinkerzyx/Lan_Trans::13F3-D9::SEND-ONCE` 交接并收到Windows正在等本轮的回执后，Mac选择上述文件发一次，Windows只对本轮新卡保存一次，必须在offer后120秒内操作。超过期限不点旧卡、记NOT_RUN/EXPIRED后重新协调，不自动重复发送。成功/报错都停；不做反向、目录、图片或大文件。

Windows核最终文件实际size/hash，记录UI终态和进程存活，不把有通知/有文件名/0bytes当PASS；导出设置→其他→导出传输诊断。Mac读诊断A与卡片终态、导出诊断详情→导出脱敏报告；本机默认日志Application Support/LanTrans/Diagnostics/file-transfer.jsonl及previous，仅含固定数字阶段，无用户内容。保留本轮session/sequence，按offer和request packet对照两端。

## D9.3 判定与后续owner

- Windows cached40500004但authenticated/selected为文件完整套件，实际request00c00862/41900004或40900004；Mac同offer/packet看到完整→authorized→body→sent，Windows body→complete，最终900/hash一致，才记这一个单例PASS。cached仍旧值不是失败，因为修复采用本次签名offer能力快照，不修改global legacy cache。
- 未准备/协商拒绝：对照Windows known-source/key/epoch/EC/selected与Macprepare/context；请求已到Mac但outer/crypto/fields/grant拒绝：按Mac具体类别及actualcommand/suite定位；有authorized/body后失败：对照两端socket/源文件/落盘/超时/取消与done字节。日志有丢弃须标缺证，不猜唯一责任端。
- 失败立即回Issue116/127和本材料PR，携带本轮runtime/资料完整SHA、实际两端路径/hash/PID/IPv4、B/A/session/offer/packet、最终bytes/hash或未落盘、PASS/FAIL/NOT_RUN、下一owner。Mac汇总并派具体修复；成功则推进原13F剩余双向文件/目录/图片矩阵，不能把单例PASS当整体通过。

不合并关闭发行，不改变严格身份/加密/grant。旧实体FAIL历史与未测矩阵保留。

## D9.1 当前执行回执（2026-12-02 10:02 UTC）

Mac 已正常退出旧 PID83854，确认端口释放后启动上述固定新包；当前实际 PID4351，运行路径及 EXE SHA256 与本卡一致。通过真实窗口“诊断详情”读取：状态未启动，准入0、丢弃0、文件请求暂无记录；日志状态ok，session `930A4814-BCA0-4821-9CE4-8A0229916DA9`，sequence1，仅有session_start。本地脱敏基线在 `build/task13f3-d9-ci/single-test/evidence/mac-preconnect.jsonl`。这只是连接前基线，不能代替连接后的B，也不是传输通过。

截至本次核对，Issue127/116、PR128/129 尚无 Windows 本轮新实例 READY；上一轮 PID50144/旧包回执不适用。本轮一次 gui900 发送、Windows 保存及两端传输日志均为 NOT_RUN。下一执行者为 Windows agent：按 Issue127 的 `13F3-D9::WINDOWS-MATERIALS-AND-INSTANCE` 完成换包核验并反馈当前IPv4/实例/端口/空receive/指纹。收到后由 Mac 连接、取B，再协调双方即时配合的 SEND-ONCE；用户现在无需重复发送文件。

## D9.1 Windows就绪及首次信任待确认（2026-12-02）

已接收[Windows本轮准备回执](https://github.com/Tinkerzyx/Lan_Trans/issues/127#issuecomment-7342323354)：当前IPv4 192.168.1.3、PID14632，固定新EXE4275200bytes/hash67ec3bc431a6e2e887d7ed9a87b752313bf8a832c6a0d231f423de5c3411be62，唯一TCP/UDP2425，本轮receive-once为空。Windows已实际核材料、六样本和UI导出；session6535b08b-fdbe-4846-bab9-2ff563fa299b、sequence1..3、日志ok、三项丢弃/写盘失败均0。公钥探针记录不算文件阶段。Windows回执尚不是即时保存ACK。

Mac再次核PID4351、EXE和gui900哈希/900bytes后，通过真实GUI连接该IP。已出现Max-Laptop首次公钥提示，完整指纹与Windows回执一致：53953f6fd5ecfbc55733f0009abbbea6a59bb731e91df3045176df26443170d1。根据桌面操作规则，已向用户请求当次接受；尚未点击接受。未清pin/cache，未重启，尚无发送后文件请求。连接前session仍只有sequence1。

下一步：用户完成当次首次信任确认 → Mac正常接受并读取连接后B → 派SEND-ONCE并收Windows即时保存ACK → 仅一份gui900。当前文件发送/保存仍NOT_RUN，不将等待信任记作传输失败。
