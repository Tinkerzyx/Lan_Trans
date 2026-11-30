# 13E2B3B2C2 生产启动状态与回滚

## 13E2B3B2C2 生产启动状态与回滚（2026-11-30）

最新独立读取Issue38 Windows正式接收B3B2B完整1f530eb4b4cd31b3931f6bde3dca4d8de374408e、CI46480131290双端success。C1 PR41/Issue40尚无review，精确CI46485093283起初运行/排队；按独立增量继续C2，不称已合并或产品验收。

生产实验库公开Start现在必须先显式Prepare，直接复用C1独占0.0.0.0:2425监听事务、原MessageCenter接收worker及100ms pump，不调用仍被host门槛禁止的原legacy startup（不启动TCP/旧CryptoManager/旧Store）。不自动Prepare，不读第二身份Store，不在本轮运行真实生产入口。已准备过程仍进程单owner。无主动ENTRY/EXIT广播，C3及UI未接，本地running不代表在线、认证或送达。

新增24字节LT_ICState（generation偏移16）与LT_ICGetState，固定宽度/全输出清零/串行只读、无存储或网络副作用。NEW→PREPARED→STARTING→RUNNING；port仅RUNNING发布。重复Start BUSY且保留运行state；队列满在绑定前LIMIT，无新socket。端口冲突BUSY并发listener_bind_failed，回PREPARED保留Store/身份/目录，可原句柄重试。绑定后的pump/worker注册或异常失败由既有Stop屏障等所有work，再关闭fd/目录/Store，FAILED/last_start_error与transport_start_failed；不复活旧runtime，需新句柄。显式Stop清旧事件、发STOPPED，幂等且状态/代次稳定，关闭句柄禁止Start。原select接收线程要求fd<FD_SETSIZE，绑定事务在发布前拒高fd并关闭局部描述符。

测试archive公开Start默认仍阻止网络；新增仅测试编译的EnableStart只允许loopback/临时或指定测试端口，exhaust1/2分别真正填满64timer或16worker槽，再调用同公开Start，生产库没有这些测试API/字段。旧loopback测试入口也走同startTransport。测试不读生产MacIdentity/Store，不绑定2425或广播当前LAN。

新StartupTests覆盖：端口冲突后同句柄重试、运行快照/完整port、并发8线程重复Start+state、Stop屏障/代次/不可重启/释放端口；真实timer满导致pump失败、真实worker满导致pump已登记后worker失败，完整fail-closed、failed诊断、端口释放、新prepared owner在旧失败句柄Free之前可取得Store；队列满不绑定。C11校验新固定ABI；原真实UDP发现/key/显式确认/密文/重试/回执/16KiB基线保持。

下一Mac C3周期ENTRY/EXIT、presence/接收节流与完整B3B2C收口，再B4原LanTrans UI及有界实体互通。附件文件/目录/图片及12E2替换回归/13F仍待。B3B2C/B3/13E2整体未完成，C2不等于产品ready。原92源/Windows app core win7/版本/三个既有tests/files修改保持；未发行，不自动增版本。

实际验证：`bash tools/check-ipmsg-core.sh`退出0，日志`build/ipmsg-core/check-startup.log`，包含新C2及全部旧原内核/真实UDP测试，原92源一致性、生产nm无测试API/旧窗口依赖保持。随后仅补测试断言，单独重编运行C11生产归档测试和StartupTests均退出0：无Prepare生产Start不绑定；FAILED后显式Stop仍发布STOPPED事件。`git diff --check`通过。未改Chat/codec，本轮未重复check-macos-chat；新同SHA双端CI待GitHub创建。
