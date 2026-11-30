# 13E2B3B2C3 周期发现、presence与接收节流

## 13E2B3B2C3 周期发现、presence与接收节流（2026-11-30）

C2完整d343568cb470624658bbc227e6406435d92cc19a已由Windows在Issue42回执接收实现子范围，无阻塞；精确CI46486267142双端success已独立核对。C1源码已另审通过，但自身精确CI46485093283 Mac仍排队，依赖链未全部最终接收，不误写已合并/产品验收。

复用已有共享LT_Discovery（不改其源码/协议）：启动立即Refresh，10秒ENTRY刷新、ANSENTRY反向挑战/ENTRY和NOTIFY应答及45秒离线判定；原MessageCenter的100ms pump驱动同目录tick。实际网卡枚举使用up/broadcast IPv4、排除loopback、去重最多16个广播端点，每10秒刷新接口；正式仍单socket 2425，无额外监听/TCP/身份/Store，原legacy startup继续关闭。收到的现代发现选项/名称/主机名及真实来源入共享presence，不落原Config/UserManager旧网络分支。共享联系人最多512，key发现缓存仍32/明确配置lane最多8，不把发现列表扩大当成信任扩容。共享周期定向动作最多256，控制队列64/总128包4MiB；背压时发现动作可丢弃，下次周期重试，不把send成功当在线或送达。

新增实验C快照LT_ICPresence616字节（peer偏移36）与Count/At，固定长度UTF8/ASCII，online/away/configured分开，last_seen为单调时间；LT_ICReceiveStats24字节查询admitted/dropped，失败清零。快照读取无时间推进/网络副作用。presence_changed聚合至每秒最多一次，不逐包入UI事件；配置和信任仍由旧票据/指纹路径控制，离线/EXIT不删除pin或停止已确认Chat。EXIT仅匹配当前来源端点才置离线/撤销未确认提议，不接受旧来源撤下新路由；NOTIFY保留0x100离开状态，SetAway及运行中SetProfile发送原v1 mode4资料通知，绝不改身份或自动信任。

启动成功后才启用公告；有序Stop/Free先关闭回调准入并等全部原runtime/timer/worker，再生成最多48个去重EXIT目的地（广播及已见联系人），经同原UDP fd MSG_DONTWAIT尽力发送，最后关fd/目录/Store。EXIT无重试/等待，异常/丢包用对端45秒过期兜底；退出清旧控制/租约，EXIT不受已满数据队列阻塞，单独受48*4096上限。启动注册失败不公告。整个关闭不反向同步等公共coreQueue。

接收在解析/密码学前按单调固定1秒窗口全局200包、每IPv4 160包、来源表最多64项（端口变化不新建IPv4槽）准入，计饱和uint64统计；拒收在目录actor外退让5ms，避免线程空转。目录拒绝诊断最多8/窗口，Chat拒绝诊断每lane最多8/秒；正文/送达语义事件不被诊断配额抑制。合法回执仍走旧Chat，本上限之内保留127待发包下回执回归，超限包可丢弃由既有网络重试恢复，无新密码算法或另一重试机。

测试构建Start不枚举真实接口/广播，使用测试API唯一loopback目的地；确定时钟通过仅测试文件中的子类覆写，正式无时钟/身份/端口运行时覆盖。PresenceTests覆盖共享10秒/45秒、端点EXIT匹配、NOTIFY/away/profile、发现不建信任、全局/单IPv4/64来源表边界、诊断上限/下窗口恢复、满控制队列退出优先、真实公开Start到原线程的ENTRY/NOTIFY、公共presence/计数、Stop屏障后的同源EXIT和关闭后清输出。旧密文发现/key/16KiB/重试/回执、C2失败回滚/Store释放全部保持。C11新增固定ABI断言。

实际命令：`bash tools/check-ipmsg-core.sh`退出0，日志`build/ipmsg-core/check-presence.log`，包含上述新增和全部旧检查、原92源一致/production nm无测试或旧窗口符号。`bash tools/check-discovery.sh`退出0，日志`build/ipmsg-core/discovery-c3.log`，原共享状态/codec自测及双独立进程UDP回环通过，无LAN扫描或广播。`git diff --check`通过。未改共享Chat/codec，未重跑旧独立Chat脚本，Windows基线交新同SHA CI。三个既有tests/files改动未纳入；未发行，VERSION与Windows/native原源码/原92源不动。

下一执行方Mac：B4把既有LanTrans UI接入新原内核transport/快照/明确指纹控制，先可离线验证生命周期和呈现，再派有界实体双机发现/文字。C3实现通过不等于B3B2C整链接收、产品ready或Windows GUI实机互通。附件授权/连接取消/文件目录图片、12E2替换采用回归与13F仍待；依赖审阅/精确CI若有阻塞先回修。用户当前无需操作客户端，Windows本轮只代码审阅，反馈Issue/PR双处。

补充边界验证：公共presence允许空显示名，按长度复制且零长度不调用memcpy；未指向特定peer的发现控制帧在测试出包快照中保持peer全零，不按68字节从空NSData读取。新增离线原收包入口→控制出包回归，无网络绑定。

依赖CI补核：C1 run46485093283随后completed/failure（Windows success、Mac cancelled）；已对原完整beeaf7b297b2443ecbc8ea36301dc011b98454c5执行`gh run rerun 46485093283 --failed`，新尝试queued，未最终通过。此前“仍排队”是旧状态，依赖链等待本精确重跑。
