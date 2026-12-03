# 任务143：Mac大目录与固定进度修正

基于main `0ffb8d9c128f8ab45ee063e96e2814c4f704ea2e`，整合Windows PR144最终
`b8a8c781739fa413e61b94f0b38a6fbf80148d1f`。Issue142保留实机失败，Issue143跟踪本修复。

Windows证据7370754270确认源53852条目、46520文件、7332目录、2271699755bytes，深度16、最长名124UTF8bytes，当前只读扫描无循环/访问失败；原现场TCP顺序未完整捕获，不能将扫描位置直接当作现场计数。旧Mac4096限制已用同一合成边界程序独立复现：root+4096 children于child4096返回失败；修后同程序4094/4095/4096/53852/60000 children全部完成。说明确定存在容量缺陷，不夸大为现场唯一分支已由旧日志证明。

## 生产实现

- 去除Stream和原producer的目录4096条目门槛，计数使用uint64_t，仅诊断；未改LT_F_OFFERS=4096的offer防重放限制。
- 原Mac发送遍历/formatter、Windows已有FILE/FS网络字段继续复用，不新增wire或未认证旁路。保留重复名/规范化碰撞、32层、64GiB正文、root闭合、no-follow/exclusive落盘、上下文与加密验证。
- 收发各自对活跃层级保留的名称索引/列表按名称bytes+128计账，64MiB资源预算，不是全树条目数限制；退出层级释放计账，producer正文队列仍1MiB。分配失败或资源不足正常失败，不静默跳项。此计账为元数据估算，不是进程RSS上限。
- Mac普通源目录发送前以固定root fd递归预统计FS，原有源symlink拒绝策略保持。枚举/类型/深度/体积/目录变化正常报失败，扫描每项检查Stop，发送期间仍核源文件与目录变化；不是文件系统原子快照，同总量内容替换不承诺检测全部变化。
- 接收保留已认证offer的FS，动态announced仅内部解析使用，正文实际落盘量为done；发送也不再用announced覆盖FS。已知FS时分母固定，结束核总量相等且完整root闭合，目标提交前核不匹配；总量绝不代替目录结束检查。
- 旧端目录FS=0按未知总量兼容，包括空目录；native/Swift允许该目录done>0/total0，普通文件仍保留done<=total约束，UI显示已传输字节/未知。失败时固定FS和实际done保留。
- 原120秒绝对期限仅用于等待offer接收，正文传输不再因累计两分钟中止；保留10秒无数据超时。没有为本次失败声称命中原两分钟限制。
- 接收错误13条目/路径格式、14提前EOF、15深度、16重复名称、18解密、19与预统计总量不符、20名称索引内存预算，磁盘I/O仍4；category5失败诊断携实际error，修复此前默认error0误导。真实路径/文件名/正文不进入默认数字日志。

## 验证

- 同一DirectoryLargeBoundaryTests程序，旧main实际parser行为FAIL(child4096)，新实现PASS，包括60000条目；该用例接入check-ipmsg-core。
- Stream回归覆盖旧临界、53852/60000、错误原因分类、所有截断、非法/重复/规范化碰撞/root/depth/64GiB与取消。
- 原Mac实际producer到实际磁盘sink：54000个4字节文件，逐份核data、总量216000；嵌套兄弟4100文件及取消屏障/Stop/join/源改变拒绝保留。
- 原CoreFileLane/Facade/Swift与独立加密oracle：接收实际Windows捕获树加5000个零字节文件，已知FS65575；Mac发送5000文件加嵌套/空目录/零文件，多chunk实际base64和hex请求，独立解密核所有文件与offer FS85554；未知总量partial/cancel、早EOF/旧context/恢复/不覆盖保留。
- 新FileHost/Swift metadata覆盖unknown目录done>total与非目录非法进度拒绝。
- Windows PR144改动已静态复核及Python语法检查，四文件范围正确；实际Windows基线为对端回执，本机不能执行Windows构建。最终双端CI仍须绑定整个组合完整SHA。

实际本地命令和结果见handoff及GitHub回执。开发中首次独立worktree测试缺少cryptography，改用既有build/crypto-python虚拟环境；unknown目录早期漏过native host done<=total验证导致回归超时，已修host与Swift两层，不跳过断言。真实失败目录未重传，旧用户实例不换包，实机复测待固定最终云端同批包，版本0.3.4不变。


## 云端时序及小文件分块修正

旧run47061066869只有EOF且丢失Swift退出信息；44870b8补诊断/大型操作90秒后，run47063874491明确Swift caller446在90秒超时、对端已读4522文件，Windows均成功。原producer每formatter write单独next（每小文件header/body各一块）使定时发送循环大量调度。现next只合并已排队的连续块至最多32768bytes，不等待凑满、队列仍1MiB、原wire字节/顺序不变，保留90秒上界。新增确定性预排128个header后返回块>1024且<=32768断言，54000文件逐份落盘及独立base64/hex全字节回归仍通过。完整原核集成、production build与PackageTests本地全通过，结果日志/tmp/lantrans-pr145-coalesce-*；新云端结果见PR145回执。旧两次失败保留，不把本地结果称云端通过。
