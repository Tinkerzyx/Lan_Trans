# 13F2-R3 整合版本实机验收

交接标识：`Tinkerzyx/Lan_Trans::13F2-R3::INTEGRATED-DEVICE-READY`。

## 当前结果（2026-12-03）

- R3.0：Windows本批READY已接收；Mac已正常换为同批整合包并自动连接。
- R3.1：用户确认三项正向接收及嵌套/空目录结构正确；Mac日志3项发送终态通过，Windows接收端hash补核中。预览4→4→3没有agent独立截图，按用户操作卡完成反馈记录，不补造观察。
- R3.2A：用户追加Windows→Mac真实多层文件夹用例，接收257895914bytes后失败，state7/error3；没有Mac取消命令。正在核同offer发送端证据，尚不能确定具体解析分支。
- R3.2B：原两个兄弟junction合成用例尚未执行。R3.3在线/隐身尚未执行。

当前证据与下一owner见[实机结果](../reviews/task-013f2-r3-device-results.md)和[进度清单](../references/task-013f2-r3-progress.json)。文末“未启动”等文字为换包前材料快照，不代表当前实例状态。

## 本轮固定代码

- PR140最终 `d00ef173662efc9f0f19b7b3557bd5ddb8cebbb6`，Windows接收review6164186865，CI47038387843双端成功；merge `f4c4a0e37e8735fb193c92af229bdac5ff2f2614`。
- PR141最终 `a789a4050c4cac8745ea7bf1aa9d2c81cd9f422b`，Mac复审接收review6164329434，CI47043358832双端成功；merge/final main `0ffb8d9c128f8ab45ee063e96e2814c4f704ea2e`。
- main树 `389a156f82cd6f464c8379972604e04b13de7659` 等于本地 `git merge-tree` 预期，包含两个完整已审head。整合main验证run47045326380，最终结果与实际artifact/hash见任务回执；不能拿任一单独PR旧包充作整合包。

本轮是开发候选实机测试，不做正式发行，候选0.3.4不变。Mac自身的源symlink跟随策略尚未统一，本轮联接源只在Windows创建；Mac接收普通物化目录，不创建链接。

## R3.0 Windows准备交接

对象Windows执行端。等最终main run成功后，领取同一次run的Windows产物；核GitHub artifact、内部EXE路径/size/SHA256、当前唯一TCP/UDP2425、实际新PID及IPv4，正常退出旧程序后换新实例。准备新空接收目录，回复本轮READY，不能沿旧包READY。记录本轮日志session起点，暂不发文件或点旧卡。

Mac owner固定同批Mac包并核内部hash/签名，正常换实例前确认旧草稿和活动传输，保留身份缓存。双方READY且现场可配合后才进行以下发送。没有即时保存ACK时不提前offer，超时不点旧卡；失败按日志定位，不反复重启或换用户文件碰运气。

## R3.1 待发列表与顺序发送

使用下列字节固定的合成数据，放各端独立work/send，目录可使用本地build输出，不把用户文件放进来：

| 项目 | 内容 | 字节 |
| --- | --- | ---: |
| A.txt | UTF-8 `LanTrans R3 synthetic file A` 后一个LF | 29 |
| B.json | UTF-8 `{"test":"R3","value":900}` 后一个LF | 26 |
| Folder-A/nested/data.bin | 0至16的连续17个字节 | 17 |
| Folder-A/empty | 空目录 | 0 |
| Folder-B/note.txt | UTF-8 `LanTrans R3 folder B` 后一个LF | 21 |
| Folder-B/zero.bin | 空文件 | 0 |

Mac本机已生成材料位于build/task13f2-r3-device/send，fixture-manifest.json记录每文件SHA256；生成不等于已发送。

1. 点击联系人行右侧空白，核自动连接，正常无需人工抄指纹。拖入A.txt、B.json、Folder-A、Folder-B，核只出现4项待发列表，对端没有新offer；重复加入A.txt应不重复。
2. 移除B.json，核剩3项；这一步不发送。核文件／目录名和移除按钮，无用户文件路径上传。
3. Windows执行端先回本次即时接收ACK，Mac点击发送一次。Windows逐项接收A.txt、Folder-A、Folder-B，每项保存后才能自动推进下一项；核总共3条实际offer，B.json未收到，不点旧卡。当前不是一次保存全部附件的协议。
4. 两端导出本轮传输日志，按offer/request标识交叉核；接收文件逐字节/hash、空文件与空目录存在。至少有现场观察和文件hash才记PASS，不能用CI替代。

可补单独合成暂停用例：新2项批次，当前项等待接收时按“暂停后续发送”，完成当前项后不出现下一offer；点击发送才继续。若拒绝当前项，应保留失败/未发项供用户决定。中断/旧context自动重发负例已有自动测试；实机不为了凑用例破坏用户会话或反复断开。

## R3.2 Windows联接源到Mac

Windows创建新synthetic root和一个外部target，target含17字节data.bin及empty空目录；在root下建两个兄弟junction分别指向target。提前在本机准备，不触碰用户工程目录。Mac回本次即时保存ACK后Windows发送root一次，Mac保存到新空目标。

核两个入口各自包含完整data.bin和empty，文件hash与源相同，接收目标都是普通目录，传输没有静默漏项。循环／post-offer断链／锁文件的失败与恢复已由Windows真实双实例和CI覆盖，本轮不在用户当前传输中反复制造失败。Mac向Windows已在R3.1覆盖普通目录，本轮不声称Mac源symlink跟随已实现。

## R3.3 在线／隐身（尚未有本批实机证据）

不重传文件，双方依次在线→隐身→在线：另一端联系人绿点消失／恢复，历史仍可查看；隐身端仍可发现其他在线人。已有消息或公钥交换不应使隐身联系人自行恢复在线。UDP退出为尽力通知，观察至少一轮广播，保留时间和两端观察，不能承诺瞬时全网一致。

## 反馈与归档

反馈在本任务Issue、PR140/141引用及总Issue116；给固定main、双方包/hash/实际实例、每个R3子项PASS/FAIL/NOT_RUN、目标hash/树清单、日志位置和下一owner。原始设备地址/身份/路径/文件内容留本机，不上传私有资料；公共回执仅传合成结果与必要固定产物信息。

下一owner先Windows执行端R3.0 READY，随后Mac协调双方操作。用户当前无需手动配置IP或重复确认指纹；到包与双方准备齐全时给明确的一次操作卡。本轮未完成前不称完整实机验收，也不发行。


Windows同批材料已核：run47045326380，standalone artifact15690472966，GUI kit artifact15690617216，两处EXE逐字节hash一致。内部LanTrans-0.3.4.exe为4291584bytes，SHA256 `cc7743074c5e196ec7c7e678c9ceb59e23dcf019b0babbc4f8074b85be1832f0`。最终Mac材料与main结果以本任务Issue142正式READY交接回执为准，本文不能作为客户端已经换包的证明。


最终main run47045326380已completed success，Windows144043690088全21步/Mac144043690411全20步success，无失败/skipped。双方材料与哈希记录在docs/references/task-013f2-r3-packages.json。Mac artifact15690768384，zip/API digest已核，正常codesign --verify --deep --strict通过；app内部4177600bytes，SHA256 `0843a473a2d97410dba49155f9320418eb5fef9ac2beb5198530395fe522d2ca`。本地已解压至build/task13f2-r3-device/mac-extracted/LanTrans.app，未启动／未替换用户当前实例；这不是实机READY。本任务Windows R3.0已可领取最终同批EXE准备换包，不能沿旧单独PR产物。
