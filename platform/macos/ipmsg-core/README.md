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
