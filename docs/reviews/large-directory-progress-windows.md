# 大目录与稳定进度：Windows 配套

用户明确要求：取消目录4096项硬上限，按原目录结构直接传输，使用发送前已知总量计算进度；不能因大量小文件而要求压缩或过滤内容。任务 #143，现场证据仍在 #142。

## 已有协议与两端责任

基于main `0ffb8d9c128f8ab45ee063e96e2814c4f704ea2e`。Windows `LT_SendMessage`递归统计，`EngineService::Send`将每项结果写入 `FileInfo::Size`，`ShareInfo::EncodeMsg`沿现有已认证附件FILE字典的FS传递。接收 `Inbox.totalBytes`同样取offer Size。本轮不新增wire字段，也不新增未认证进度旁路。

Mac `MacFiles.cpp`目录接收却强制`incoming.size=0`，随后接收/发送以sink/stream的动态已发现量覆盖`meta.size`。Mac另有`CoreDirectoryStream::MaxEntries=4096`拒绝；Windows生产发送/接收没有这一目录项数限制。以上Mac生产修改由任务143明确派给Mac owner，本Windows提交不代替Mac完成。

Mac需取消目录项数硬门槛（不能误删用于防重放的`LT_F_OFFERS`），保留路径/根闭合/重复名/循环/I/O/上下文等检查，使用足够宽的计数和合理的数据结构；发送前已知FS与动态announced分开，FS已知时分母固定，旧端无总量时显示未知/已收字节，不把动态已发现量当完整大小。Mac源目录同样应先统计再发送FS。文件系统不是原子快照，源发生变化需显式处理，不能借固定大小提前宣布成功；结束仍核根闭合/流终态。未来确需总量修订时另设计绑定offer的认证更新，不为已有FS再开不必要的控制信道。

## Windows生产改动

修复发送失败后进度清零：按packet/fileId保存该项终态已发送字节；snapshot将活动重试的当前字节覆盖该项旧尝试，汇总其他项，避免失败归零或重试重复累计。成功/失败状态仍独立于bytes，排入TCP发送缓冲不等于对端落盘确认。此项不改变总量或原核传输协议。

## 实际验证

- `tests/source_links.py` 新增5000普通文件加空目录的真实双向加密传输，逐个核内容，检查接收前/传输中/完成后双方total固定20000bytes，完整通过；原联接/真实循环/offer后断链/锁源恢复保持。
- `tests/ipdict_file_pair.py` 独立解密生产offer，确认目录FS实际携带递归1792bytes；64MiB合成目录用认证请求中途断开，失败保留正的部分进度和固定总量；同offer新request重试，用独立CTR解密核真实正文和root闭合，最终bytes等于总量，不叠加上次失败字节。全部通过，含原单文件/短header/隐身回归。
- `build.ps1`与`tests/build-peer.ps1`通过。日志 `build/large-directory-build.log`、`large-directory-peer.log`、`large-directory-pair.log`、`large-directory-oracle.log`。完整基线结果见本PR回执。

开发中中断用例最初8MiB可全排入loopback缓冲，已改64MiB及小接收窗口以保证真实部分发送；重试接收最初双方等待EOF超时，已按原协议解析root闭合再关连接。最终上述定向用例exit0，不将中间失败算PASS。

待Mac取消限制/固定已知总量并上传后，再审生产改动和最终整合CI，固定同批包复测真实大目录。本轮仅用合成数据和隔离端口，不重传用户目录，不换当前运行包，不发行；候选0.3.4不单独bump。
