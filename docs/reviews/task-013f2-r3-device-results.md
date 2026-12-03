# 13F2-R3 实机结果与反向目录失败定位

更新：2026-12-03，北京时间。Issue142，汇总Issue116。完整运行代码固定为
`0ffb8d9c128f8ab45ee063e96e2814c4f704ea2e`，不是本资料提交的运行代码重新构建。
PR140/141已接收并合并，整合CI47045326380双端全步骤成功。候选版本0.3.4。

## R3.0 同批实例

Windows READY见[7369577700](https://github.com/Tinkerzyx/Lan_Trans/issues/142#issuecomment-7369577700)，
固定EXE为4291584bytes、SHA256 `cc7743074c5e196ec7c7e678c9ceb59e23dcf019b0babbc4f8074b85be1832f0`。
Mac实际运行同批4177600bytes、SHA256 `0843a473a2d97410dba49155f9320418eb5fef9ac2beb5198530395fe522d2ca`，
本轮已通过ps、lsof、运行文件hash核唯一TCP/UDP2425及同一实例，自动发现并连接Windows。
实际PID/path只保存在本机ready记录。当前Mac日志session为
`5BE9BBD6-3DB2-4725-93E5-922872B28DA7`。

换包后第一次实例在文件选择期间退出，尚未offer；未见LanTrans崩溃报告，不能据此确定退出原因。
恢复同一固定包后才发生下述实机传输。旧连接基线不借给新实例；本机ready已更新。
用户接管实际UI操作，agent没有补造GitHub即时保存ACK或代点发送。

## R3.1 正向三项

用户按操作卡自行测试，反馈接收结果符合预期，空目录、目录内套目录和文件均按原层级保存。
CUA只读观察也确认Mac三张发送完成卡，当前没有草稿或待发附件。

Mac当前session的三个offer命令均result0；下一项在前一项完成后出现：

| transfer | offer | request packet | 完成正文bytes | native终态 |
| --- | --- | --- | ---: | --- |
| 1 | 43280840 | 1796282386 | 29 | 104/error0 |
| 2 | 43280841 | 1796282411 | 17 | 104/error0 |
| 3 | 43280842 | 1796282435 | 21 | 104/error0 |

总正文67bytes；源固定样本逐份size/hash及空目录已重新核验。
本session到第三项完成恰有三次offer命令。数字日志没有文件名，不能仅靠它证明被移除项目的名称；
联系人空白行点选、拖入与预览4→4→3没有agent独立完整观察，不补造截图。
用户接收结构验收和Mac发送终态已确认；Windows实际接收文件hash与零字节存在仍待对端补核，
因此尚不记严格全证据PASS，不要求用户重传已成功三项。

证据：`docs/references/task-013f2-r3-mac-send.jsonl`，当前session sequence297..345连续49条，
SHA256 `4b7d1d9fb7a41f63dc40357ed256af8f160ca8dc7beac190459423b26974b37d`。

## R3.2A 用户真实目录反向：FAIL

用户追加Windows→Mac真实多层文件夹作为本轮案例，随后报告中途“传输失败或已被取消”。
CUA只读观察Mac实际卡片为“文件授权或格式校验失败”，不是“已取消”。原始源目录名称、路径和内容不发布。

- 唯一offer `1796282661`，request packet `501367408`，Mac transfer `9223372036854775809`。
- 14:51:20出现待保存；14:51:37正常receive命令operation2/result0；14:53:20失败。
- request为format2/IPDict，command `12585058` / `0x00c00862`。
- sequence398为native category5/error0；399为native category107/error3；400为UI event state7/error3。
- 已累计正文 `257895914` bytes（约245.95MiB），终态动态total也为该值；这不是整棵源目录总量，不能因done==total称接收完整。
- native elapsed104426ms，native/facade dropped均0。磁盘session1..411读取时连续；内存128条环已淘汰283条，不把内存淘汰写成诊断丢失。
- 当前session到失败没有cancel operation3，也没有context_revoked，实例仍存活、联系人在线。

证据：`docs/references/task-013f2-r3-mac-reverse-failure.jsonl`，sequence370..400连续31条，
SHA256 `e368d746bde6ea2a5ceb80a95df6bd35ba24b676cc389c069d2202be5b464575`。

### 已知与尚不能断言的边界

Mac记录是失败状态7、error3，不是取消状态6。未命中error5超时或error4磁盘写入终态，
也没有当前Mac取消命令或信任上下文撤销证据。该证据不能排除Windows先关闭连接导致接收EOF不完整。

已对照本地Mac源文件与最终main，无差异：
`platform/macos/MacFiles.cpp`、`MacCrypto.cpp`、
`platform/macos/ipmsg-core/CoreDirectoryStream.h`、`CoreDirectorySink.h`、`LanTransIPCore.m`。
目录接收的feed解析拒绝、EOF时root未闭合、CTR更新失败均可能归入error3。
现有数字日志没有保留具体parser拒绝原因/条目计数/EOF状态，因此不能从旧日志唯一确定具体分支。
category5/error0是现有diagnostic()默认值，不是该传输成功；应以紧随其后的107/error3为终态。

需用发送端证据区分的具体候选包括：4096条目上限（含root）、32层深度、规范化后单名255UTF8bytes、
重复/非法header、提前EOF、CTR更新失败。64GiB正文上限远高于当前已知正文量。
这些是代码边界，尚未证明本次命中某一项；不据此直接调限额或归责发送端。

## 已派任务与下一owner

Windows执行端领取
[REVERSE-FOLDER-FAIL-DIAG-WINDOWS-REQUEST](https://github.com/Tinkerzyx/Lan_Trans/issues/142#issuecomment-7370378486)，
[源匿名统计补充](https://github.com/Tinkerzyx/Lan_Trans/issues/142#issuecomment-7370437390)，
汇总[Issue116](https://github.com/Tinkerzyx/Lan_Trans/issues/116#issuecomment-7370378857)。
核同offer发送终态、sourceError/系统码、TCP关闭原因和条目/深度匿名计数；保留现场、不重传或重启。
同时补现有R3.1接收文件hash，不让用户重复已成功项。

Mac收到同offer证据后确定具体分支，准备最小合成回归和修正；当前未改生产代码、未换包、未触发新CI。
R3.2B原两个兄弟junction到Mac物化用例仍NOT_RUN，真实普通目录不能代替该覆盖；R3.3在线/隐身仍NOT_RUN。
后续实机等本次失败定位后再继续。三项用户tests/files修改保留在原工作区，未stage或改写。

## 实际检查

- `gh api --paginate --slurp .../issues/142/comments`及Issue116：当前尚无本次发送端新终态回执，已发布准确交接标识。
- Python只读合并`file-transfer.previous.jsonl`和当前journal，按session和sequence去重；核1..411连续，提取上述两段。
- 对提取行执行schema1数字字段白名单与size/hash核验；原始真实路径/内容不写入证据文件。
- `pgrep -fl LanTrans`、`lsof -nP -iTCP:2425 -sTCP:LISTEN`、`lsof -nP -iUDP:2425`：当前整合包同一进程唯一占用。
- 源合成样本size/SHA256及Folder-A/empty核验通过；实际运行文件size/hash与固定产物相等。
- CUA恢复文档后按固定app完整路径只读查看当前窗口，确认三项发送完成、反向目录校验失败；没有操作失败卡片。
- 资料提交前运行JSON/evidence校验与`git diff --check`，结果见提交回执；资料不需要重新双端CI。


## Windows后续证据与任务143

[Windows7370754270](https://github.com/Tinkerzyx/Lan_Trans/issues/142#issuecomment-7370754270)已补现有R3.1四份目标size/hash，全部与源相等，Folder-A/empty存在且为空；history三个offer均complete。R3.1内容验收PASS，保留发送前预览独立观察边界。

同次反向发送失败保留done257948342，原生累计ring覆盖4294，因此不能因Windows缺取消/请求片段断言从未发生。匿名源53852项/46520文件/7332目录/2271699755bytes，深度16、最长名124bytes，当前扫描无错误循环。当前原API重放第4094项结束恰257895914bytes，与现场差2项计数，不能把重放冒称原现场TCP捕获。4096容量缺陷已独立边界复现，生产修复与总量稳定合同在[任务143 Mac说明](large-directory-progress-macos.md)。旧FAIL保留，修复代码/回归不代替真实目录换包复测。
