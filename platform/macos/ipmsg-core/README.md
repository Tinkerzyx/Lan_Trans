# 原Mac IPMessenger派生内核目标

这是13E1的独立、离线内核目标，不是新的LanTrans运行入口。最终路线仍为原Mac通信内核基础加LanTrans界面；本步先抽离旧窗口依赖并验证C/Swift事件接线，不替换生产引擎或启动第二套服务。

构建：bash tools/build-ipmsg-core.sh。检查：bash tools/check-ipmsg-core.sh。产物为build/ipmsg-core/libLanTransIPCore.a；仅依赖系统Cocoa/Security/SystemConfiguration及开发工具，无Sparkle、原XIB或原窗口控制器。Cocoa保留NSImage/NSFont等数据类型，不意味着创建NSApplication。

## 来源和实际采用代码

原始来源是upstream/ipmessenger-macos（官方0.14.3）。构建先核对docs/references/ipmessenger-macos-files.json中全部92文件的集合/大小/hash，再在build唯一暂存目录复制src并应用upstream-headless.patch。补丁采用零上下文格式，严格依赖前面的原始字节校验和git apply --check，不修改原快照。派生文件在build中，补丁和桥接是版本管理的实现来源。版权和完整许可见原树及docs/references，打包阶段仍需携带所用通知。

直接编译原MessageCenter、Config、UserManager/UserInfo、RecvMessage/SendMessage、RecvAttachment/RecvFile/RecvClipboard/SendAttachment、RetryInfo、CryptoManager/CryptoCapability/RSAPublicKey、RefuseInfo、DebugLog及NSData/NSString类别。类和协议由CoreNames.h隔离命名，避免与实验app或未来其他ObjC对象混名。链接静态库须使用-ObjC以载入原类别；检查脚本已如此链接。

原MessageCenter的UDP/TCP、发现/应答、消息回执/重试、附件授权/任务、目录收发流程均在派生目标中，非另写一套替代实现。但本C入口只开放创建/阻止未就绪启动/元数据解析/事件/停止/销毁；编译保留不等于这些网络流程已接线或已验证。没有把生产网络交给旧MacSession并声称完成替换。

## 最小派生变化

| 位置 | 变化 | 当前行为 |
| --- | --- | --- |
| MessageCenter.h / CoreHost | 弱宿主提供器与报告/收信回调 | 不引用AppControl或NSApp.delegate |
| startupServer开头 | 宿主/网络提供器就绪门槛 | 本桥接永远未就绪，先于Config/CryptoManager/密钥/socket返回NOT_READY |
| 原NSAlert/端口对话框/退出应用 | 改报告事件；bind失败直接返回 | 不弹旧窗口、不更换端口、不退出LanTrans |
| 重试耗尽原用户询问 | 报retry_exhausted并走原取消清理 | 不无限自动重试；后续LanTrans明确重试命令在联网阶段接 |
| 开封/不在通知及收到消息 | 改宿主报告/收信回调 | 不创建NoticeControl/ReceiveControl，跨语言消息映射尚未开放 |
| RecvAttachment/RecvFile | 同一弱宿主及文件失败事件 | 不弹权限窗口；文件路径/写入/传输本阶段不开放 |
| Config更新方法 | 从原应用updater剥离 | 核心无自动更新能力；产品更新由LanTrans负责 |

构建脚本检查静态库的未定义符号：不能出现NSApp、NSApplication、NSAlert、AppControl、PortChangeControl、NoticeControl、SendControl、ReceiveControl或SPU原窗口/更新依赖。

## 生命周期和所有权

LTIPFacade强持有一个派生MessageCenter及有界事件队列；MessageCenter和附件弱持有CoreHost。公开头LanTransIPCore.h只暴露不透明句柄、固定宽度字段及显式UTF8长度。输入同步复制，输出由调用者缓冲接收，没有ObjC/C++对象、回调或借用内存跨ABI。调用者须串行调用，不能重入/并发Free或使用已释放句柄。

队列最多128事件，输入最大64KiB；解析失败不发布部分事件。Read容量不足保留事件并报告所需长度；Pop需匹配generation。Stop丢弃旧队列、代次递增、断开宿主并发出STOPPED，停止后拒新工作，重复Stop不重复发事件。Free释放本句柄对象。

本阶段从未开始网络、线程或定时器；Stop取消的是离线工作/队列，不冒称已证明运行中线程退出。未来原sharedCenter、UserManager单例、线程/定时器回调须在13E2按一个生产会话归属统一，代次检查扩展到真实异步完成；不能直接启用多个本离线句柄来形成多个生产监听。

Config和CryptoManager等仍作为原内核编译依赖保留，并未接LanTrans提供器。它们的旧NSUserDefaults/密钥存储/身份主键不能进入生产；当前Start前置门槛使这些启动副作用不可达，元数据路径也不调用它们。13E2须先接现有MacIdentity/ChatStore和单一存储，再开放网络。不得通过简单把coreNetworkReady改YES就当完成接线。

## 已验证与未验证

C11检查固定ABI、容量不足不写/不消费、空队列和停止代次；Swift调用同一静态库，对现有6组Windows legacy参考核对中文/emoji、ID、64位大小、目录/多附件和类型，检查无效UTF8/NUL/损坏和部分合法输入不发布部分事件、队列上限、停止后拒绝及独立句柄。

这是原解析器→实际宿主桥接→C ABI→Swift的离线数据通路，不是虚构网络消息。LT_IC_MESSAGE为后续保留类型，本阶段不发布认证聊天事件。未来身份/信任/现代IPDict/加密附件/实际回调取消/目录体仍需按13E2验证；12E2原请求缺口未因本步自动完成。普通CI应用artifact仍是现生产Mac应用，不能当作已换内核的LanTrans产品。

## 13E2A 更新 当前实现边界

13E1描述为历史基线，以下为当前行为。公开入口和原宿主回调已统一进入内部串行队列，不再仅依赖调用者串行；Free仍不得与外部正在使用同一句柄的调用竞争。V1 Read/Pop两次调用的配对仍由调用者串行，支持并发消费者的新V2使用generation+sequence精确消费，不能把旧Read结果误用于下一事件。

显式LT_ICPrepare在生产库调用现有LT_MacIdentityRead及lt_chat::Store(productionStorePath())；不接受用户身份/存储路径覆盖。它会读取机器身份并可能创建既有LanTrans目录中的私钥，必须由应用在后台明确调用，不在Create或检查程序自动执行。准备好的token实际写入原MessageCenter，原init的系统用户名默认值已去除。私钥不跨ABI，CopyPublicKey只导出公钥。现有生产路径为ChatStore已有的LanTransDev路径，不另造目录/Keychain命名空间。

同进程仅允许一个准备中的派生内核持有提供器；第二个返回BUSY，且不打开第二个Store。失败释放准备租约；Stop/Free关闭提供器并释放租约。这个约束只覆盖本派生目标，尚未代替正式应用入口处停用旧MacSession的接线，也不是跨进程锁。原应用尚未调用新Prepare，未与旧引擎并启。

V1事件仍32字节，新LT_ICEvent2为64字节、abi_version=2，复制code/text/peer各UTF8 span和状态、序号；宿主正文不再丢弃。原收信回调会提供peer与正文，但标记upstream_message_unverified/NOT_READY；V1拒绝读取这种消息，避免旧布局吞掉未核验状态。当前没有真实网络输入，不把此消息桥接当认证聊天。存储错误只发稳定错误码，不包含路径或私有材料。

队列增加4MiB总字节限额；宿主回调溢出使该句柄关闭并发明确event_overflow事件，API输入超限则返回错误。异步回调先复制数据，再按捕获代次送串行队列；Stop/Free之后的旧回调不能进入新owner。生产身份准备是同步串行操作，Stop会等待在执行的系统/存储操作完成后关闭；此阶段没有运行原UDP/TCP线程，不能据这些测试声称已验证原socket线程取消。

测试库libLanTransIPCore-test.a以LANTRANS_IPCORE_TESTING独立编译，固定TEST身份和临时Store入口仅存在该库；生产库nm检查无LT_ICTest符号。测试库的公开Prepare拒绝生产路径，测试需显式调用隔离测试入口。测试使用真实ChatStore/MacCrypto实现生成临时密钥，重开同目录验证同一公钥；没有读取实际机器身份或用户存储。测试路径用POSIX realpath规范化，保持Store现有拒符号链接规则，不改保护逻辑。

Start仍总返回NOT_READY。原Config/UserManager/CryptoManager单例、端点/定时器/UDP-TCP线程和加密适配尚未完成，不能简单改coreNetworkReady为YES。接收13E2A后，13E2B要把这些接点实际统一到原内核会话并保持单一身份库，然后才在LanTrans界面验证发现/文字。12E2和文件/目录合同未因本步自动完成。

## 13E2B1 回调准入与订阅归属

MessageCenter现在弱持LTIPSubscription而不是直接持Facade。订阅在创建时固定generation，弱持原owner；coreReport/coreReceivedMessage转发其不变代次，不读取停止后的owner新代次。当前句柄停止后不重启，未来每次实际网络订阅/任务必须持当次订阅票据，不能让旧任务通过原引擎重新查询新host。原socket/timer尚未启动，不把本步写成真实网络线程已适配。

receiveCode在复制正文和dispatch之前，通过NSLock预留pending预算：最多128个数据回调、每条64KiB、待投递合计1MiB。已完成事件队列仍独立最多128条/4MiB，两者预算分别明确，相加有界；NS/dispatch对象固定开销不按UTF8负载计算。回调超限原子关闭准入，至多再调度一个终止block；后续回调不继续投递，不无限排队。已获准的工作在执行/因关闭或旧代次拒绝/异常时finally归还预算；复制失败也归还预算并只安排一次终止，不递归重试分配。Stop/Free先关闭准入。

测试库增加暂停/恢复实际串行队列与只读pending计数，均不进入生产库。消费暂停时分别灌256条小回调和256条60000字节回调，实际预留恰为128条和17条（加code开销后不超过1MiB），恢复后计数/字节归零、明确overflow终止。Stop后再暂停灌256条，预留保持0。延迟实际LTIPSubscription在Stop/Free后执行并完成计数，不能写入新owner。

## 13E2B2 配置和联系人上下文

Facade现在各自强持纯内存Config和原UserManager，原MessageCenter通过lt_bindContext持同一组对象。所有MessageCenter内Config.sharedConfig/UserManager.sharedManager读取改为实例上下文。Config.init只初始化已用的内存值/空集合，默认2425及显示名LanTrans，日志关闭；移除原NSUserDefaults初始化/保存实现，save和sharedConfig明确抛受边界捕获的错误，不静默落回旧持久化。未处理的上游UI偏好不作为产品配置，后续按实际需求显式补齐。

MessageCenter.sharedCenter/UserManager.sharedManager和全局包序号入口禁用，原消息发送/文件请求改用实例lt_nextPacketNo，实例内同步分配并对INT32上界拒绝。原isAttachmentAvailable不再偷偷构造全局MessageCenter，在本未联网阶段返回NO。CryptoManager的原共享访问仍在未开放网络代码内，后续B3必须接生产密码学，不能用此目标直接打开网络。

UserManager原全局NSNotification改为会话自己的usersChanged块，块捕获该会话不变订阅票据，订阅弱持owner。Stop先关闭回调准入，再断通知、清联系人并断开原MessageCenter上下文，释放Config/UserManager。独立会话的显示名和联系人互不污染。

新增SetProfile只接受有界UTF8显示名（拒控制字符），不能覆盖身份；CopyEntryProfile调用真正原makeEntryMessageData编码，不发送报文。它是便于后续接LanTrans显示名的入口，当前可离线核对。生产Prepare前如身份尚未绑定，输出也不能当作可直接发送的完整认证发现包。配置只内存保存，不冒称持久用户偏好已经接入。

B2当前只完成配置/联系人/引擎对象归属，不是原线程生命周期完成。原performSelectorInBackground、dispatch_after、重试NSTimer和附件timer仍由Start门槛挡住；下一代码段须把原任务实际启动/停止/取消与订阅票据相连，原socket的退出/等待须单独验证，然后B3密码学与B4界面。禁止把ready置YES跳过此剩余工作。

### B2延迟发现任务（R1）

原5秒补发和随机ANSENTRY使用每实例LTIPRuntime（dispatch timer source），待执行/执行中合计64任务、登记与Stop竞争有关闭屏障。Facade在断Config/Users/Store前取消待执行任务并等待执行中的原块，任务带创建时不可变宿主订阅；工作块不允许同步回调C门面或从自身Stop。详见 `docs/reviews/task-013e2b2-delayed-runtime.md`。生产Start仍关闭；原UDP/TCP/连接/下载线程以及重试/附件NSTimer尚未全部接管，不能据两处延迟任务的取消测试宣称B2完成。

### B2监听/收信worker（R2）

原UDP/TCP监听和收信处理使用LTIPRuntime登记的并发worker（queued/running合计16）。Stop关准入、取消/等待延迟任务、等worker结束，随后实际shutdown关闭fd，Facade最后断Config/Users/Store；原1秒select超时保留。ready门槛外不启动，真正启动失败清理且单次尝试。旧连接/下载worker显式拒绝，自动剪贴板下载不触发、未接的附件能力不宣告；retry/trash定时器仍待后续。实际范围/隔离验证见 `docs/reviews/task-013e2b2-workers.md`，不能据空闲IPC循环声称已联网或B2完成。

### B2重试/过期定时器（R3）

派生RetryInfo/SendAttachment使用内部LTIPTimer，可失效、周期或单次，实际仍用R1系统dispatch source；与延迟发现共享64槽，无主RunLoop依赖。原retry0.75秒/三重发、ACK键及24小时过期不变。invalidate立即关句柄准入、异步取消，已执行回调由Stop等待；不得在旧集合锁内同步等待。Stop后清retry/附件记录，替换键/早ACK/登记失败都有明确处理。原网络Start、附件发送/连接/下载仍关，B3/B4待接，详见 `docs/reviews/task-013e2b2-timers.md`。

### B3A离线密码学/信任提供器

内部CoreProviders复用同一Store.ownKey与pin，显式指纹确认，签验/封装/打开直接用既有LT_C*接口；不导私钥、不自信任/自动换钥。原CryptoManager单例/直接startup明确拒绝。此为低层离线全IPDict帧原语，尚无语义身份/端点/重放或原MessageCenter生产接线，不发布已认证消息，也不改公开LanTransIPCore ABI/Start门槛。下一B3B原流程及状态队列接线，详见 `docs/reviews/task-013e2b3a-crypto-provider.md`。

### B3B1可信会话状态与原收包入口

CoreChatLane独立串行拥有既有LT_Chat，原MessageCenter先路由IP2及已配置peer的v1回执；同Store pin创建上下文，UID/端点/重放与正文语义通过后才经固定Subscription发布认证V2正文。旧原回调仍unverified。SEND只存128包/4MiB队列，单peer、无socket pump/公开配置；Prepare只建未配置lane，Start仍关闭。close先等runtime再stop lane，最后free Store，不反向同步等coreQueue。下一B3B2发现/确认/多peer映射及真实发送和tick，详见 `docs/reviews/task-013e2b3b1-chat-lane.md`。

### B3B2A确认控制与多peer

Facade现在绑定CorePeerDirectory，单Store下最多32提议/8配置lane，票据进程内不复用并绑定完整提议、精确指纹确认；已知pin不自动激活，活动key/端点不静默迁移。新增实验固定C控制快照160字节/offer/confirm/枚举/入队，系统随机起始包号，所有peer共用128包/4MiB未发送预算与目标轮询。仍无发现/公钥交换或socket pump/tick生产接线，Start关闭；未来worker直接调内部目录，不能反向同步公共core门面。详见 `docs/reviews/task-013e2b3b2a-peer-control.md`。

### B3B2B原发现/交换与socket pump

原UDP入口现在直接驱动目录发现/GETPUBKEY/ANSPUBKEY及Offer，旧KeyExchange codec抽到ChatStore共享；原MessageCenter注册runtime pump经同socket非阻塞发送和Chat tick。EAGAIN保留租约，错误报告，已收回执/超时的wire按既有pending期限丢弃，不延后补发；Shared新增只读PendingUntil，无新重试状态机。测试专用入口跑真实127.0.0.1:0原线程/双向密文/16KiB/回执/重试/Stop，生产Start尚关，LAN广播/默认启动及UI接线未做。详见 `docs/reviews/task-013e2b3b2b-discovery-pump.md`。

## 13E2B3B2C2 生产启动状态与回滚（2026-11-30）

最新独立读取Issue38 Windows正式接收B3B2B完整1f530eb4b4cd31b3931f6bde3dca4d8de374408e、CI46480131290双端success。C1 PR41/Issue40尚无review，精确CI46485093283起初运行/排队；按独立增量继续C2，不称已合并或产品验收。

生产实验库公开Start现在必须先显式Prepare，直接复用C1独占0.0.0.0:2425监听事务、原MessageCenter接收worker及100ms pump，不调用仍被host门槛禁止的原legacy startup（不启动TCP/旧CryptoManager/旧Store）。不自动Prepare，不读第二身份Store，不在本轮运行真实生产入口。已准备过程仍进程单owner。无主动ENTRY/EXIT广播，C3及UI未接，本地running不代表在线、认证或送达。

新增24字节LT_ICState（generation偏移16）与LT_ICGetState，固定宽度/全输出清零/串行只读、无存储或网络副作用。NEW→PREPARED→STARTING→RUNNING；port仅RUNNING发布。重复Start BUSY且保留运行state；队列满在绑定前LIMIT，无新socket。端口冲突BUSY并发listener_bind_failed，回PREPARED保留Store/身份/目录，可原句柄重试。绑定后的pump/worker注册或异常失败由既有Stop屏障等所有work，再关闭fd/目录/Store，FAILED/last_start_error与transport_start_failed；不复活旧runtime，需新句柄。显式Stop清旧事件、发STOPPED，幂等且状态/代次稳定，关闭句柄禁止Start。原select接收线程要求fd<FD_SETSIZE，绑定事务在发布前拒高fd并关闭局部描述符。

测试archive公开Start默认仍阻止网络；新增仅测试编译的EnableStart只允许loopback/临时或指定测试端口，exhaust1/2分别真正填满64timer或16worker槽，再调用同公开Start，生产库没有这些测试API/字段。旧loopback测试入口也走同startTransport。测试不读生产MacIdentity/Store，不绑定2425或广播当前LAN。

新StartupTests覆盖：端口冲突后同句柄重试、运行快照/完整port、并发8线程重复Start+state、Stop屏障/代次/不可重启/释放端口；真实timer满导致pump失败、真实worker满导致pump已登记后worker失败，完整fail-closed、failed诊断、端口释放、新prepared owner在旧失败句柄Free之前可取得Store；队列满不绑定。C11校验新固定ABI；原真实UDP发现/key/显式确认/密文/重试/回执/16KiB基线保持。

下一Mac C3周期ENTRY/EXIT、presence/接收节流与完整B3B2C收口，再B4原LanTrans UI及有界实体互通。附件文件/目录/图片及12E2替换回归/13F仍待。B3B2C/B3/13E2整体未完成，C2不等于产品ready。原92源/Windows app core win7/版本/三个既有tests/files修改保持；未发行，不自动增版本。

## 13E2B3B2C3 周期发现、presence与接收节流（2026-11-30）

C2 d343568cb470624658bbc227e6406435d92cc19a实现范围已被Windows接收，CI46486267142双端success；C1源码通过但自身Mac CI仍待，整链未最终接收。当前C3复用共享Discovery的10秒ENTRY/45秒过期、源端点EXIT/NOTIFY/离开状态；生产原单socket周期公告、有序Stop屏障后尽力EXIT、独立未认证presence616字节及traffic24字节快照、200全局/160每IPv4/64来源表与诊断节流。信任/Store/Chat仍走既有明确确认路径。

完整实现/边界/测试见 `docs/reviews/task-013e2b3b2c3-presence.md`。实际 `bash tools/check-ipmsg-core.sh` 与 `bash tools/check-discovery.sh`退出0，日志分别`build/ipmsg-core/check-presence.log`/`discovery-c3.log`；原92源、生产符号、全部旧基线及新原socket上线/退出/快照/压力/恢复通过，只有loopback，无生产Store/实际LAN广播或客户端操作。新同SHA CI/Windows审阅待核，三个旧tests/files修改未纳入。下一Mac B4原LanTrans UI接新transport及明确确认控制，再另派有界实体双端发现文字；附件文件目录图片、12E2替换回归/13F仍待，不能称整条任务或产品验收完成。

依赖CI补核：C1 run46485093283随后completed/failure（Windows success、Mac cancelled）；已对原完整beeaf7b297b2443ecbc8ea36301dc011b98454c5执行`gh run rerun 46485093283 --failed`，新尝试queued，未最终通过。此前“仍排队”是旧状态，依赖链等待本精确重跑。
