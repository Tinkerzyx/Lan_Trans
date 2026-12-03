# 13F3-D2 一次普通文件诊断复测

交接Tinkerzyx/Lan_Trans::13F3-D2::SINGLE-RETEST，故障Issue116，前代码诊断审阅PR118。runtime完整e37f93dfc1ff1092102ada4d9911a27745e34f32已ACCEPTED；CI46760093386双端全steps success，checkout00a75ee8b6783e2d41b3156b5de4f30d9fa3b1b7同tree a42a90d791ca9f5fda31525dd32deb30bb7f9006。版本仍0.3.4，必须按哈希换包，不用版本猜。

## 当前分工与准备

Mac agent已核两包/签名/900字节样本；本机新程序路径build/task13f3-diagnostics-ci/mac-extracted/LanTrans.app，样本build/task13f3-diagnostics-ci/single-test/send/gui-900.json。精确哈希见../references/task-013f3-single-retest.json。现在未启动/替换旧实例。

Windows agent收到本卡后立即仅准备材料：从[GUI artifact15547432879](https://github.com/Tinkerzyx/Lan_Trans/actions/runs/46760093386/artifacts/15547432879)下载到独立build/task13f3-windows目录；核acceptance-build.json source/EXE哈希和gui-900样本，准备空receive-single目录；回Issue116/本卡PR材料READY、完整资料SHA、runtime/checkout、EXE本端路径/hash、样本hash、当前IPv4、当前旧实例信息。不要用户代为转达，直接回GitHub；不重编、不再跑CI、不换包/启动/发送，等待Mac确认用户当次可配合后发切包信号。

用户当前只需答是否方便这轮换包复测和当前WindowsIPv4，不需要提供原JSON/DMG内容或执行开发命令。Mac agent负责Mac退出/启动/读诊断/一次发送；Windows agent负责Windows核包/正常退出旧实例、启动新包、保存接收及结果记录，用户仅在agent无法操作的具体GUI步骤配合。

## 用户确认且双方材料READY后

1. Mac在Issue116/本卡PR发本轮START-SWITCH信号，注明实际IPv4。两端正常退出各自旧LanTrans，只允许固定新实例，核PID/path/哈希和2425 owner；不强杀、不清key/pin、不改系统策略。进程有未完成非测试操作时先停并说明。
2. Mac启动固定新包连接本轮WindowsIPv4，完成正常发现及完整64字符指纹核对；变化/缺失则停，不盲接收。保持同局域网，仅先观察文件能力就绪，不发聊天/其他附件来热身。
3. Mac点“诊断详情…”记录发送前固定分类/计数快照B。不需要用户读源码或找日志。Windows确认空receive-single及可见会话就绪后，Mac仅用“选择文件…”选固定send/gui-900.json，一次；Windows保存一次到receive-single/gui-900.json，不能覆盖既有目标。若目标已存在，另建全新接收子目录并在发送前固定，不能临时覆盖。
4. 成功或报错后都停止发送；Mac立即读取诊断快照A和卡片/终止提示，Windows记录最后可见阶段、错误原文、进程是否仍运行、该预定目标是否存在/bytes/hash。不再次点保存旧卡，不重发，不换别的JSON/ZIP/DMG/图片，不断连或重启补证。成功也只说明这一固定合成用例通过。
5. A-B差量判读：context撤销增加按具体分类查；accepted/complete+rejected且无authorized先查请求认证/offer授权；authorized/body_started后失败查源/流/网络；accepted不增且无撤销先查到达/端点。累计计数没有精确先后顺序，多类同时变化不能强行认定因果；必要时Mac离线最小回归，不扩大现场采集。

## 反馈与停止

Issue116和本卡PR双处：本标识、完整runtime/资料SHA、实际包path/hash、当次IP/PID、B/A诊断纯类别数字、用户反馈/agent直接观察区分、单次样本/目标hash及PASS/FAIL/NOT_RUN、下一owner。不得含原文件/聊天正文/密钥/原始网络帧。Windows额外网络诊断/抓包/转储不在本卡范围。

下一owner Windows材料READY→Mac确认用户/发START-SWITCH→双端执行一次→Mac汇总归因/定向修复。未收到确认和材料就绪不自动切包。未认定根因已修，不继续原矩阵，不合并关闭发行。旧F2故障与legacy偶发历史保留。
