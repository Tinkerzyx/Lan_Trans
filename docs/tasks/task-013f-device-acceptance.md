# 13F 双端验收与分发收口

主线为已接收E完整2ae7981c097b6f8d34f9ea0022d49ca7640734e9，CI46743417197 attempt2双端全部steps成功。Windows接收仅代码/隔离证据，不等于实体通过。版本0.3.4，旧用户原JSON退出事件及legacy偶发等待保留。此卡整合B4F、12E2/12F，不沿用旧包重复发送。

## F1 固定材料与双方READY

标识Tinkerzyx/Lan_Trans::13F1::WINDOWS-MATERIALS。Windows执行/审阅端先核材料、反馈READY，暂不启动或发送。

- [Mac ZIP artifact](https://github.com/Tinkerzyx/Lan_Trans/actions/runs/46743417197/artifacts/15540671180)，[Windows GUI包](https://github.com/Tinkerzyx/Lan_Trans/actions/runs/46743417197/artifacts/15540450707)。七天保留，过期不得静默换包。
- artifact名称/Windows acceptance-build.json中的源码为CI合并快照e0607bf132aaca5bd3343311afed5f72a02de5b3，其parents是D base和已审head；Git tree与已审head同为b0690795586e8c626f1660c2b524d7c452a0a8aa。文档提交后不重编二进制，必须分别记录review head、CI checkout、资料提交。
- 程序精确SHA256/bytes、四图片样本见../references/task-013f-materials.json。Mac已下载两artifact核哈希和Windows全部sample清单，Mac ad-hoc签名通过、LT_ICCreate存在，未启动安装；Mac本地路径build/task13f-ci/mac-extracted/LanTrans.app。Windows需独立核本端路径/EXE hash、清单样本hash及产物来源，勿拿同版本其他EXE代替。
- 单文件复用GUI包send-to-mac中的gui-900.json（900字节，SHA256 c031d3cbdc37699d7c6765bd4bba658b3b41611b5681243b9e742a67123a2508）、empty.bin、boundary-17.bin、中文资料.txt、sample-1MiB.bin。四种真实图片使用本资料提交tests/fixtures/task13f/source.{png,jpg,gif,bmp}。
- 两端agent仅在各自独立测试目录放副本，按同一清单准备发送/接收区；额外准备“目录 资料/嵌套/中文17.bin”（boundary-17内容）、“目录 资料/嵌套/empty”空目录及zero.bin空文件。记录相对树及每文件hash。不得选择用户文档/真实聊天附件。取消用本地合成64MiB文件（如传得过快，明确取消未覆盖，不重复循环）。
- Windows回执：标识、完整review/checkout/资料SHA、artifact链接、路径/程序hash、样本核验、READY或阻塞、当前是否已有实例。不要发起客户端、退出他人程序、操作信任、改变策略/权限或发包。
- Mac协调端核双方READY后向用户确认两端当前可配合和当前Windows LAN IPv4，再进入F2；不能沿用旧192.168.1.7或历史PID表示当前就绪。只保留各端一个指定程序实例，旧实例由操作者正常退出，不强杀、不删pin/key。

## F2 按顺序执行的现场卡

1. 两端启动固定程序，核标题LanTrans Ver. 0.3.4和同一套LanTrans界面，记录程序path/hash/PID与2425占用。Mac连接当次Windows IPv4。观察双向发现；核对完整64位公钥指纹后明确接受本次目标。缺失/变化/不匹配即停，不盲重启。
2. 双向各一条短UTF8含换行文字，分别记录送达标记/收件/重复数。继承B4F用户已反馈发现文字成功的历史，不反推本构建通过；补Windows本侧材料/送达/EXIT回执。
3. 12E2替换回归：先Mac→Windows只发一份gui-900.json，Windows正常保存到未存在目标。逐阶段记录出现卡片/保存按钮/选目录/确认/完成/进程持续运行，核900字节及hash。任何退出或卡住立即停止，不重发；此次合成通过不证明用户原JSON问题根因已修复。
4. 上一步通过后才双向各做：空文件、17字节、中文名、1MiB；按空→17→中文顺序连续三份，上一份终态后再发下一份。核每份size/hash、卡片终态和双方进程持续运行；不将网络发出当落盘。
5. 双向各发一棵固定目录树，核嵌套/中文文件、empty空目录、zero空文件及全部hash。再以已存在的目标试一次不覆盖，原内容保持。首次目录实现不要求恢复远端权限/时间。
6. 双向各用“发送图片…”发送PNG/JPEG/GIF/BMP。接收保存前不生成自动预览，保存后核原始文件hash与受限缩略图；GIF为首帧。另选PNG走“选择文件…”应仍按普通文件处理。不得发用户图片。
7. 合成大文件传输中取消一次，核取消终态、未发布最终目标/无自有.part残留；完成后新17字节传输正常。来不及取消则记未覆盖，不推断通过。然后断开一次、观察EXIT/最多45秒离线，重连一次核新明确指纹确认；旧文件/选图窗口不得作用到新会话（可只验证不启动发送，不循环操作）。
8. 正常退出，核端口释放/进程结束，保留测试结果；不自动删除用户文件/清密钥。权限拒绝/系统策略阻断先记录，不改系统设置绕过。

## F3/F4 反馈与出口

每行：方向、用例、源码/产物hash、观察者（agent直接/用户反馈）、预期/实际、目标bytes/hash、PASS/FAIL/NOT_RUN及最后可见阶段。日志不带私钥、聊天正文或完整用户路径。失败停在用例，Mac定向分派修复/最小复测；不把失败后未跑用例填通过。

本Issue和对应PR双处反馈，携带交接标识、完整SHA、范围、证据位置及下一owner。F1对象Windows材料核对；F2由Mac协调，两端操作者执行；F3发现问题由对应开发端修，Mac汇总接收；F4在实体矩阵通过后另行准备正式签名/安装/分发，当前不发布、不合并关闭PR。

当前状态：F1 Mac离线材料已核，Windows READY待收；F2全部未执行。不向用户要求编译或开发命令。缺一方READY时仍可做材料核对，但不发送现场消息。
