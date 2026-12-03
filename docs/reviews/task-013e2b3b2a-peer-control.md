# 13E2B3B2A 对端确认与多联系人控制

交接标识：`Tinkerzyx/Lan_Trans::13E2B3B2A::WINDOWS-REVIEW`。对象Windows代码审阅端，状态实现/本机检查通过，待本增量审阅及精确CI。基线B3B1完整 `1720faf13c32ee894524cb69bce8be4bfdbcda10`（Issue #34 / PR #35）已正式接收，Mac独立核CI46451331159同head/双job success。新完整SHA/Issue/PR由发布正文固定，不把前置已审写成已合并。

## 本次实现

CorePeerDirectory独立串行控制已有CoreChatLane，最多32总记录、8个配置会话，共用同一提供器/Store/ownKey；未确认记录120秒到期，读快照/offer/confirm/tick时清理。原MessageCenter通过路由协议绑定目录，按实际来源地址/端口选已配置lane，仍由既有Chat验证peer/端点/正文/重放/回执。其他发现v1仍留原流程，未接自动发现或公钥交换。

Offer通过现有提供器严格检查LT3、公钥DER/self/变钥及Store pin，只记录不可变peer/key/endpoint/fingerprint，不自动信任或激活。每次新建/替换待确认记录生成进程内不复用的uint64票据，耗尽拒绝；票据不得跨进程持久化。Confirm按peer、当前ticket和64字节精确指纹匹配，绑定整份提议，拒过期/替换/旧句柄快照；已知pin也须明确激活。活动peer不能静默换key/endpoint，两个身份不能占同一端点。无热换钥/撤销/活动端点迁移策略，当前需Stop后新会话。

配置上限检查先于pin写入。起始包号由系统SecRandom取正31位、零值重试最多4次；失败明确ERROR，无固定值/时间/环境或测试override回落。随后复用原Store.accept及LT_Chat工厂。若用户确认已持久化但后续配置资源失败，确认pin保留而会话不激活，调用可重试；相同提议读取时刷新known状态，不伪装完成网络连接。

目录将所有配置/Store操作与各lane调用串行编排，公开CopyPublicKey也经目录，避免core直接访问该提供器而包状态在别的线程并行操作。网络worker后续须直接调用内部目录/路由方法，不能同步调用公共C控制门面反调coreQueue。固定宿主继续只异步入B1；Stop仍先等原runtime，再关目录/所有子lane，最后释放Store。配置只使用远端身份，自己的身份仍唯一来自既有提供器，没有新增生产身份覆盖。

新增实验C控制API：OfferPeer、PeerAt、PeerCounts、ConfirmPeer、SendTextTo。固定160字节LT_ICPeerOffer含struct_size/known/ticket/ipv4/port/configured/68字节peer/64字节指纹/reserved0；无尾NUL，输入显式长度，失败清输出。configured是已建立内部上下文，不是在线/网络已就绪；SendTextTo成功只代表密文入队，不是已送达。

所有peer共用128包/4MiB未发送预算，操作前保守预留，并不随peer数量成倍放宽；各lane/Chat自身pending/recent等合同另计，不宣称整个程序只有4MiB。取包轮询各peer并附带不可变目标peer/地址/端口，避免串线/饿死。未接socket pump，也未自动调用tick定时器；正式Start继续NOT_READY，现LanTrans UI/旧MacSession入口不切换。

## 实际验证

`bash tools/check-ipmsg-core.sh`退出0；新增PeerControlTests通过真实公共C API与测试构建的隔离Store：

- 提议端点替换使旧ticket失效，错误指纹拒绝；活动改址/换key、端点复用拒绝，错误输出全清零，同份已激活提议幂等。
- 两peer配置/出包，轮询得到正确peer与目标；真实临时peer Chat加密包经已Prepare的真实Facade/原MessageCenter入口，V2交付语义认证正文/稳定peer，ACK有正确目的地并被既有peer状态接收。
- 未发送队列接近上限时，v1回执不预留出包空间、不关闭健康对端，仍更新delivery并保留原127个待发送包。
- 32记录/8配置上限、先拒配置容量再写pin；跨peer总体出包上限、所有已接受包恰好取一次、排空后背压恢复。
- Stop清目录/所有上下文后释放同Store；重开公钥/pin复用但不自动激活，新提议不能用旧句柄ticket确认，即便身份/公钥相同；配置上限未成功的peer没有被写pin。
- C11新增sizeof160/offsetof8/24静态断言及Prepare前控制拒绝，保留旧ABI检查；全部原C11/Swift参考/Store/B1/B2/R1/R2/R3/B3A/B3B1回归继续通过。

首次编译-Wblock-capture-autoreleasing发现同步block捕获输出参数风险，已改为block内强持快照、返回后再写输出。原92源/正式测试符号/旧UI依赖、bash语法及diff检查通过。只用临时Store/临时peer和纯内存包，旧worker检查仅AF_UNIX IPC；未生产Prepare/用户身份Store/IP socket/客户端或数据发送。版本/Windows及原三个tests/files修改未纳入。新CI待发布后核对，不预填通过。

## 范围与下一步

这是B3B2的A子段，不是整个B3B2/B3或Mac客户端完成。缺项仍包括原发现/GETPUBKEY公钥交换的实际适配、UI明确确认交互、有界真实socket发送、tick/背压/发送错误、真实可中断收包与Config/UserManager状态归属。当前公共Offer只由显式控制调用使用，未把网络包自动当已确认提议；临时表不是最终多联系人产品容量或在线列表。

Windows只审本代码/公共C合同/票据与pin门槛/目录序列化/路由与总预算/生命周期及同SHA CI，反馈本Issue与对应PR双处：交接标识、完整SHA、范围、已测未测、结论或阻塞、精确CI及下一方。无需构建Mac客户端、运行或发送，用户无需操作。

下一执行方Mac继续B3B2B原发现/公钥交换到Offer控制、用户确认入口及原socket发送/tick；原内核承担网络，不让旧MacSession代跑，不只翻ready。再B4统一LanTrans界面、有界回环与实体任务，附件连接下载/文件目录图片、12E2等价回归与13F最终验收保留。待审继续独立实施、阻塞反馈优先回修。
