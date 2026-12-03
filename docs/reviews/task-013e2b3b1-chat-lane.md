# 13E2B3B1 原收包入口与可信会话状态

交接标识：`Tinkerzyx/Lan_Trans::13E2B3B1::WINDOWS-REVIEW`。对象Windows代码审阅端，状态实现/本机检查完成，待代码审阅/精确CI。基线 `fe8468f587b913ed547eee33b81ed8c46f532cd3`，Issue #32 / PR #33，Windows正式接收B3A且CI46446101890同SHA双端success；R3修正4e55f8f也已正式接收/CI46444954661 success。新完整SHA/Issue/PR由发布正文固定，不将依赖已审误记为已合并。

## 本次接线

CoreProviders增加内部Chat上下文工厂：规范peer/DER和同Store pin匹配后，持有导入的peer公钥，借用同Store.ownKey，构造已有LT_Chat，未另造算法/身份或状态机。上下文在提供器前释放；配置前串行化Store操作，包状态交唯一lane。当前固定一个已确认peer，不能覆盖活动peer；热换钥/撤销、自动确认和多peer表没有实现，不能靠创建多个Facade绕过单Store owner。

新增LTIPChatLane：独立串行队列拥有整个LT_Chat收发/重试/近期包状态、固定Subscription、单调时钟和待发送wire队列。lane不调用coreQueue，不访问UI/socket；宿主回调只经B1异步入coreQueue，避免core等worker、worker等lane、lane反等core的环。内部send/tick均调用既有Chat；未连接生产命令或定时器调度。活动peer配置只一次，未pin返回NOT_READY；生产随机起始包号/发现端点的绑定由后续实际控制入口补齐，测试固定包号不作生产选择。

派生原MessageCenter.processReceiveMessageBuffer在破坏性v1解析前将IP2以及已配置状态的v1回执交lane。IP2无论通过/拒绝/未就绪都不回落原legacy解密路径；其他原发现v1仍留原流程。真实UDP线程仍调用此原入口，网络监听尚未打开。LT_Chat负责验签/解密后VER/CMD/UID/正文字段、端点、近期包冲突/重复和回执pending匹配，不能只因B3A原语验签就放行。v1回执沿用既有端点/UID/packet/pending校验，不宣称新增数字签名认证。

只有LT_CHAT_INCOMING会调用固定宿主coreAuthenticatedText，Subscription桥成V2 MESSAGE/status=OK/稳定peer；旧原RecvMessage回调仍unverified/NOT_READY。没有将未验证正文交出或使用旧MacSession代跑网络，也未把原版窗口作为UI。公开LanTransIPCore.h仍未增加可配置/联网命令，正式Prepare仅绑定一个未配置lane，生产Start仍NOT_READY。

SEND事件只进入最多128包/4MiB的待发送队列，操作前保守预留可能输出空间，超限关闭上下文并清队列，不做无界dispatch。该上限只描述适配器待发送队列，不是整个状态机内存：既有LT_Chat自身pending/recent/event资源合同仍独立有效。当前不会真正发送ACK/消息；takeOutbound是内部取包缝隙，尚无socket pump。收到重复包可排重复ACK而不重交正文。

Facade.close先关B1准入、等待原runtime worker/延迟任务及socket关闭，再同步stop lane清Chat/未发送包，最后断host和释放Store。lane Stop拒绝从自身回调反调，外部Stop等在途状态回调完成；停止后不交付晚到正文。没有让网络worker同步反调正在等待它的coreQueue。

## 实际检查

`bash tools/check-ipmsg-core.sh`退出0，新增ChatLaneTests.mm链接测试archive/实际派生MessageCenter与既有Chat。没有IP socket/绑定/客户端/数据发送：

- 真实隔离Store、临时peer密钥，unknown配置失败，显式指纹确认后配置成功，活动peer不能覆盖。
- 既有peer LT_Chat生成真实加密包，直接调用原processReceiveMessageBuffer入口：错误来源端点、篡改密文、签名密钥正确但UID错误均无正文/ACK；有效包一次交付正文并排队ACK，重复包仅再排ACK。
- lane产生加密消息由既有peer状态接收，peer产生真实v1回执再经原入口，错误端点保留pending、正确回执清pending。
- 64并发原入口调用，重复统计串行更新、不重复交正文；持续重复包触发待发送队列上限，关闭而非积压，未发送ACK都被清理。
- 在已认证回调中由测试信号暂停，另一线程Stop必须等待；放行后收包/Stop都完成，队列清空，新send拒绝，晚包不交正文，再释放提供器。
- 全部原C11/Swift6参考/Store/B1/B2/R1/R2/R3含P2修正/B3A回归仍通过，原92源/生产无测试符号/旧UI依赖、bash语法/diff检查通过。

测试为同组件接线/语义检查，非独立密码学oracle，不证明实体广播/真实收包I/O/Windows GUI或跨机消息通过。未生产Prepare、访问用户身份/Store或原Keychain，未升版，Windows/原92源/原三个tests/files修改保持。新精确CI发布后核对，不预填成功。

## 后续与交接

Windows审本实际工厂/队列、原入口接点、身份/端点/回执/重放语义复用、输出上限及Stop顺序和新CI。反馈本Issue及对应PR双处，交接标识/完整SHA/实际范围/已测未测/阻塞或通过/精确CI/下一方。不构建Mac客户端/安排运行发送；用户无需操作。

Mac下一B3B2：原发现/公钥交换与明确用户确认的控制入口、稳定peer到端点映射与有界多peer状态、生产CSPRNG、SEND取包到原socket的实际有界发送/重试tick及错误处理。检查配置/UserManager单状态归属、真实可中断收发I/O、能力声明与失败不降级；不能仅翻ready或并启旧MacSession。之后B4原LanTrans界面与有界回环/实体任务，附件连接下载授权取消、文件目录图片/12E2等价回归/13F待。B3B/B3/13E2整体未完成；待审不停止独立离线实现，阻塞反馈优先回修。
