# Historical archive — not current instructions

Archived 2026-12-15. This is a historical receipt/task snapshot, not a current work order or current device/package state. Follow the live development and handoff documents for current work.

Source branch: `codex/task143-r4-metadata-replay`  
Source commit: `c916e9c50e5ee71a237d858c63a0b139f30cbbb0`  
Original path: `docs/handoff.md`  
Archival form: only lines unique to the historical handoff; later main records are preserved elsewhere

---

### R4 Windows回执独立核验与实际Mac parser重放（2026-12-03）

已拉Windows7373648229绑定新offer1796289063/request958775654，sender done731000552/total2271714410/error1，ring覆盖18890，不能把缺失socket记录当无事件。当前扫描自然序第21748文件结束恰Mac done722446776；后续合法目录/1208bytes文件与首junction（累计722449143）相差2367bytes，现场原TCP序列未保留，不称已唯一定位现场触发头。

独立静态核Windows core/AttachmentSource.h::Resolve确将reparse target目录物理nFileSize复制进fdata，MakeDirHeader未归零即编码；Mac adapter在type!=1&&size拒绝。这是确定发送端兼容缺陷。真实Mac adapter+Stream的匿名合成重放测试tests/ipmsg-core/DirectoryR4MetadataTests.cpp已实际执行：11ASCII目录名size0→OK；28ASCII名1208bytes文件→OK且完整树完成；相同目录size81920→adapter ARGUMENT(1)，Stream error13，与本次类别一致。未读取/传真实文件内容或路径，不是现场TCP头捕获。

另已独立核mainwinfile.cpp SendDirFile局部BOOL find每调用FALSE，FS_TRANSINFO部分header续发完后用该局部值选择FS_NEXTINFO，可漏进入目录/文件正文；是静态确定缺陷，但本次无部分send计数，不能据此唯一归因。两项由Windows owner修复：目录header归零（整树FS总量保持）及持久化header续发后的正确状态，分别补真实MakeDirHeader/强制部分发送回归。Mac不放宽type2非零body大小校验，不过滤用户目录。

实际命令：xcrun clang++ -arch arm64 -std=c++17 -mmacosx-version-min=12.0 -I platform/macos/ipmsg-core tests/ipmsg-core/DirectoryR4MetadataTests.cpp -Wl,-ObjC build/ipmsg-core/libLanTransIPCore.a -framework Cocoa -framework Security -framework SystemConfiguration -framework IOKit -o build/ipmsg-core/r4-metadata-replay；运行exit0，以上两正例一负例全部断言通过；git diff --check通过。分支codex/task143-r4-metadata-replay只保存测试与交接，不改生产、不跑新CI、不换包/重传/清缓存。原工作区三项用户tests/files仍未stage。下一Windows最小修复/合成回归后给完整SHA，Mac复审并核新组合，再安排一次实机，不让用户反复试错。
