# 13F3-D4 UTF8误撤销修复单次验收

标识Tinkerzyx/Lan_Trans::13F3-D4::FIX-RETEST；Issue116。前D2/PR119为未含修复的诊断包，本卡取代它的包信息；操作仍按“一份合成文件、前后诊断快照、成功失败都停”，不能拿旧READY代替新包核验。

运行review完整1fa580a56df9ca7258101806090cfc9277840786，Windows PR120已ACCEPTED，精确CI46767096014双端全部steps success。CI checkout c5d132b88020e1010ce918093234dd21a5df5372与review同tree c298e54ddc8ca6b6a6b9659346baca69556741c9。完整包bytes/hash见../references/task-013f3-utf8-retest.json，版本0.3.4不作为新旧区分。

## 现在谁做什么

1. Windows agent现在直接下载/核[GUI artifact15550562583](https://github.com/Tinkerzyx/Lan_Trans/actions/runs/46767096014/artifacts/15550562583)到build/task13f3-utf8-windows，核EXE SHA256 e9e521708f40cad0350dc279c86dbb697a052b14267b7ff8e73af152b1ff5df5、acceptance-build.json checkout、gui-900 exact900/hash、全新receive-once空目录。回Issue116/本卡PR材料READY+完整资料SHA/EXE路径/hash/当次IPv4/当前实例。不要重编/重复CI，不用用户中转，不自行发送；等Mac本轮START-SWITCH再正常换程序。
2. Mac agent已核[Mac artifact15549054898](https://github.com/Tinkerzyx/Lan_Trans/actions/runs/46767096014/artifacts/15549054898)、codesign与样本。新程序build/task13f3-utf8-fix-ci/mac-extracted/LanTrans.app；exe hash cd36f06cb824fa2cbbba4cf906a70fccac648ffce9282be59c4917f4787502e6。发送样本build/task13f3-utf8-fix-ci/single-test/send/gui-900.json，900 bytes/hash c031d3cbdc37699d7c6765bd4bba658b3b41611b5681243b9e742a67123a2508。未启动新修复包。
3. 用户只需确认本轮可配合换修复包及当次WindowsIPv4，不需找原文件/执行开发命令。Mac负责Mac正常退出旧程序/启动固定新包/连接/读诊断/一次发送；Windows agent负责本端正常换包/保存一次/核目标。如GUI工具不可用，只让用户做明确的一步，不让用户自行猜测。

## 双READY与用户确认后

Mac在Issue116/本卡PR发START-SWITCH，注明本轮实际端点。两端正常退出旧诊断实例，核2425释放后开固定修复程序、核路径/hash/PID及端口唯一。公钥/信任沿用正常确认流程，需核全部64字符，不清pin/key；没有新程序已运行证据前不得让用户测试。

Mac连接并就绪后读取诊断B；Windows确认新receive-once为空。Mac通过选择文件只选固定gui-900发送一次，Windows只保存一次到receive-once/gui-900.json。成功/报错都立即停止，不重复点旧卡保存、不换其他文件热身。Mac读诊断A、卡片终态/终止提示；Windows记录提示/最后阶段、进程是否持续运行、该目标bytes/hash。全部hash相同且正确落盘才记单例PASS，不扩大成整个文件/目录/图片矩阵通过。

以A-B分类差量判读context options/其他撤销与request accepted/complete/authorized/rejected/body started/终态；多类变化缺精确时序不强排因果。若仍options撤销，需要离线进一步区分其余位，不能继续排除更多能力位来“放通”。ZIP选择另列，本次不测试用户JSON/DMG/ZIP/图片，不采集原帧/系统转储/私钥，不改网络策略。

反馈Issue116/本卡PR双处：本标识、runtime/checkout/资料完整SHA、实际路径/hash/当次IP/PID、B/A分类数字、样本/目标hash、PASS/FAIL/NOT_RUN、观察者与下一owner。下一Windows材料READY→Mac协调正常换包及单次复测→Mac按结果归因/修复。当前仍未实体验证本修复，旧F2失败/legacy历史不关闭，不合并发行。
