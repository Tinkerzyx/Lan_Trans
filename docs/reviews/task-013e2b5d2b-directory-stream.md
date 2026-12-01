# B5D2B 逐段目录流状态

> 用户最新规则：本小步保留为D开发记录，不再单独等待双端CI/最终接收。D汇总草稿为PR110，连续推进至整个D完成后加ci:full集中验收。以下原交接要求中逐步等待的部分已由docs/development.md“大分支验收与CI节奏”覆盖。

交接标识 `Tinkerzyx/Lan_Trans::13E2B5D2B::WINDOWS-REVIEW`。
完整base3cc30d96843dde7b8cfab2ee93cddd003eec74c0（D2A/PR108正式接收，CI46696430886双端全steps成功）。D1W/PR106亦已由Mac正式接收，CI46694210354双端全部steps成功，不再等待/重复导出。完整新SHA/Issue/PR见回执。

新增内部C++ CoreDirectoryStream.h，以原parser的已审LT_ICDirectoryHeaderRead为唯一头解析器，未复制目录字段编码器。Stream是单owner状态对象，不跨C ABI暴露STL，不包含socket/密钥/路径写入。caller输入已经解密的连续字节，最多65536/feed；每次只产生一个Enter/File/Body/Leave事件或不完整头None，返回consumed供caller继续尾部。Body指针仅借用本次输入，立即消费，不跨调用保存；文件0字节通过File事件表示，最后Body remaining0表示文件结束。

按四hex头长收集最多8192字节，原parser核完整header后转事件。根必须directory且与构造时已知offer根名精确匹配，根前regular/return拒绝；维护进入/返回栈及每层已见规范化basename，拒同层重复/原冒号映射碰撞。文件size控制Body消费，body即使包含NUL或看似header的字节也不重解析。depth包含root最多32、条目含root/目录/文件总4096、声明总body最多64GiB；超过立即终态失败，无body按size分配。预算是内部固定常量，无生产runtime覆盖。

状态Running→RootClosed→Complete：根return标记RootClosed，必须由caller调用finish确认本次流结束；任何提前finish、截断、额外尾字节或失败后继续均拒绝。RootClosed前不宣称完整，不能仅凭EOF在任意层级成功。cancel终止未完成流，之后feed/finish拒绝；Complete的finish幂等。该阶段没有目录落盘或提交，失败不会留下目标。D2C接实际接收时必须根据TCP/协议终止边界调用finish，不能在尚有缓冲尾字节时提交目录。

为避免将来文件线程/目录actor调用pure parser时反向等待coreQueue，本轮将LT_ICDirectoryHeaderRead改为调用线程的局部autoreleasepool+异常边界，所有parser/NSData对象均call-local，不读Facade/Store或调度全局queue。保留原guard/C ABI/失败清零；8线程各32次解析实际Windows large64头回归。原MessageCenter headless init仅读bundle/建实例内存锁和集合，不开socket。未改原92源。

测试分两类：
- DirectoryReuseTests实际原Mac sendDirectory→IPC捕获的真实小树，按1/2/3/4/5/7/16/257/65536分段送Stream，核目录/返回/文件计数、实际17字节body和finish。此为原Mac生产者字节，不是新模拟formatter。
- DirectoryStreamTests使用D1W真实Windows header拼接**合成树顺序**与body示例，明确不称Windows SendDirFile实际树流。核多种分段、每个提前EOF位置、body二进制不解析、根名/type/层级/重复/规范化碰撞、超深/条目/64GiB预算、精确64GiB声明只消费1字节不分配大body、取消/终态/尾字节，以及上述并发原parser。构造header仅用于负向/预算合成，不冒称实际Windows生成。

本轮只完成目录流边界；尚未接MacFiles的FA2 offer/请求、CTR目录receive、checked上下文撤销绑定、目录落盘/UI选择。现有普通文件与图片门控不动。下一Mac D2C：复用该状态的事件接descriptor-relative临时目录保存层，不覆盖目标、失败取消清临时目录；随后D2D接checked接收/CTR/GUI，D3复用发送、D4双方互测。不要以此纯内存用例替代落盘或实体互通验收。

Windows审状态/budget/EOF/body和RootClosed/finish契约、原parser调用线程与局部对象边界、实际源与合成树证据区别、精确head双端全steps，Issue与PR双处反馈标识/完整SHA/结论/阻塞项/实际检查/CI。当前无Windows新编码项或用户操作要求，不重复D1W。用户三项tests/files改动保持不stage，Windows产品/原92源/版本0.3.4不动，无生产Store/客户端/当前LAN/用户文件操作。B4F/图片/12E2/13F与历史准备态/last-card保留。不合并关闭发行。
