# 13E2B3B2B 原发现、公钥交换与 socket pump

交接标识：`Tinkerzyx/Lan_Trans::13E2B3B2B::WINDOWS-REVIEW`。对象Windows代码审阅端，状态实现/本机验证完成，待本增量审阅与精确CI。基线 `522f03bc293bdbe245e158378ea2e2e3af219e0f`（Issue #36 / PR #37）Windows正式接收，Mac核CI46465035103同head、Windows/Mac两job success。新完整SHA/Issue/PR由发布正文固定，前置已审不表示已合并。

## 真实接线与复用

原MessageCenter UDP worker仍是收包入口，新增原类raw send/pump方法使用同一udpSocket，不调用旧MacSession网络循环。目录现在消费现代发现/GETPUBKEY/ANSPUBKEY及业务包；v1发现沿用LT_DDecode严格语义、实际recvfrom源端点，要求规范LT3与现代能力（ENTRY/ANSWER），自己身份忽略。发现表32条、pending120秒，活动端点不静默迁移；EXIT清未确认记录，完整上线/离线/absence产品状态留后续。其他legacy业务明确拒绝，不落原CryptoManager/Config/UserManager解密或自动文件流分支；现代网络状态由目录actor拥有，profile变更也复制到actor。

从已有MacSessionEngine抽取相同GETPUBKEY公钥编解码至ChatStore公共辅助函数，两条Mac路径共用。GETPUBKEY body是现有十六进制能力，ANSPUBKEY仍`<cap>:10001-<256字节模数的512个hex字符>`，沿用严格RSA2048/e65537导入和现有能力位检查，非新算法/线协议。旧CLI路径继续原行为；新目录只答已发现、身份/来源端点匹配且能力可用的请求，500ms答复/请求节流、64控制出包上限并计入总128包/4MiB预算。只声明chat能力0x40500004/发现0x03c00000，不开放文件或弱算法回落。

合法key reply必须先有匹配发现，随后走已有Offer/指纹/ticket路径，只发peer_offer_ready诊断，不自动确认；用户控制仍使用B3B2A API。无发现/错端点/坏key/变钥不能进入可信会话。原始发现与公钥交换不是消息认证凭据，信任仍须显式确认；新版与Win完整能力0x65920006的合成reply解析兼容，不冒称实体Win已验收。

原类注册0.1秒runtime周期timer，tick既有Chat后每轮最多16个包，通过原udpSocket `sendto(MSG_DONTWAIT)`发送。控制与聊天取包轮询，待发租约算总预算；EAGAIN/EWOULDBLOCK/EINTR保留同一份wire，下一轮重试，永久错误明确udp_send_failed并释放该租约，正常sendto成功也不冒称已送达。聊天仍依既有Chat的receipt/timeout判断。泵不同步反调coreQueue，Stop先取消/等runtime timer/worker再关socket、目录和Store。

新增只读portable `LT_ChatPendingUntil` 直接查询既有pending的started+10000期限，不复制重试状态、不改已有发送/接收算法。出包带期限，收到receipt/超时后即使仍在队列或EAGAIN租约中也不会以后补发；ACK/control有10秒本地待发期限。此为本地传输队列规则及新增只读C API，不改wire字段。原UDP接收改MSG_DONTWAIT，派生buffer65536、入口上限60000，避免原32768截断合法现代长帧；不并发close正在用的fd。

## 测试证据

`bash tools/check-ipmsg-core.sh`退出0。新DiscoveryPumpTests：测试构建专用API用隔离Store/固定测试身份，仅在127.0.0.1:0绑定临时端口并注册**真实原UDP线程和真实pump**，生产库无该API：

- 真实UDP：无发现key request拒绝；ENTRY触发GETPUBKEY和带配置profile的ANSENTRY；同Store公钥回复经共有codec比对，错源/坏reply不建offer，合法reply仅建pending，未确认不能发chat。
- 显式fixture指纹确认后，Mac C控制→目录→原socket发送真实密文；先不ACK，观察实际tick重发同一封装；既有peer Chat打开原正文/回ACK，原接收入口发chat_delivered。
- peer发送16384字节正文，原UDP入口完整交认证V2，pump回真实ACK，peer pending清零。仅合成库对端，不是Windows实体客户端/独立密码学oracle。
- Stop等真实worker/周期回调结束，临时监听端口可重新绑定；只有一个Mac UDP描述符，无TCP/生产2425监听。
- 测试专用MessageCenter子类errno seam（非生产override API）：EAGAIN后保留同一租约/字节、成功重试，永久错误报告不楔住；持续背压超过既有10秒窗口后恢复，超时包没有任何后续发送尝试。
- 全部旧原内核C11/Swift/Store/B1/B2/R1/R2/R3/B3A/B3B1/B3B2A回归保持，92源/nm测试符号与旧UI依赖检查保持。

`LANTRANS_CRYPTO_PYTHON="$PWD/build/crypto-python/bin/python" bash tools/check-macos-chat.sh`也退出0：旧Chat fake-clock/C11、独立Python加密对端、信任/存储/重启、两个Mac进程、诊断恢复和启动器基线通过，验证codec抽取未破坏旧路径。默认Xcode Python缺cryptography，复用现有build/crypto-python而未安装/更换依赖。初次NSData/NSMutableData分配方法编译错误已修正，原Security弃用警告保留。bash语法/diff检查通过，新精确CI发布后核对，不预填。

## 剩余边界与交接

这是可执行的原内核回环网络原型，公开LT_ICStart仍NOT_READY，默认生产启动/2425绑定/主动或周期广播没有开启；测试绑定入口只进测试archive，生产无身份/端口覆盖开关。未读生产Store/硬件身份、启动用户应用、广播当前LAN或与用户Windows发送。原92源/Windows native ABI/版本/正式UI与三个既有tests/files修改保持。新增Shared Chat只读接口已列入审阅范围；原线协议不变。

下一Mac B3B2C收口生产启动/失败回滚/单监听、上线退出/周期发现与接收节流、稳定profile/联系人状态和确认入口；随后B4用原LanTrans UI切新transport，再有界实体发现/文字，附件/文件目录图片、12E2实际采用/替换回归与13F最终验收仍待。不能只翻ready或将此回环当生产/双机完成。

Windows只审本实际增量（含codec抽取与Shared只读C API）/原socket及租约期限/控制门槛/停止顺序/新测试和同SHA CI，反馈本Issue与对应PR双处：交接标识、完整SHA、范围/已测未测、结论或阻塞、精确CI、下一方。无需启动客户端/发送，用户当前无操作任务；待审可继续独立实施，有阻塞优先修，不合并关闭任务。
