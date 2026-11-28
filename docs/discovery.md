# 任务 3：共享发现状态与开发 UDP 探针

实现输入为 `10eacfb` 的任务 3，沿用此前验收的 v1 和 IPDict 编解码。不修改 Windows 产品协议或能力协商，不构建正式 Mac 客户端。以下报文/事件测试均为按仓库源码规则构造的测试数据，不是生产抓包。

## 源码依据与职责

- `core/EngineService.cpp::PacketReceived/DiscoverPeers/Tick`：本机排除、直接来源端点、旧地址退出保护、ANSENTRY 十秒挑战限频、1500 ms 首次发现、10000 ms 周期、45000 ms 在线租期及最多 256 个定向目标。
- `upstream/ipmsg-master/src/mainwinev.cpp` 的发现分派，以及 `mainwinmsg.cpp::MsgBrEntry/MsgAnsEntry/MsgBrAbsence/MsgBrExit`：ENTRY 进入 ANSENTRY 回复队列，ANSWER 更新联系人，NOTIFY 直接回 ANSENTRY，EXIT 置离线。ENTRY 上游以随机短延迟和队列去重避免广播风暴。
- `msgmng.cpp::MakeMsg/ResolveMsg/InitIPDict/ResolveDictMsg` 与 `ipmsg.h`：v1 正文/扩展字段、UN/HN/NN UTF-8 覆盖、IPDict VER=3 与 UID/HID/NCK/CMD/FLG/STAT 映射。
- `tests/discovery.py` 是现有 Windows 行为对照；本轮测试位于 `tests/discovery/`，不替代该 Windows 真实引擎测试。

`shared/engine/Discovery.*` 只处理显式事件、单调毫秒数和待发送动作，不读取 socket、系统时间、文件或 UI。`DiscoveryWire.*` 是帧到发现语义的适配层，复用 `WirePacket.*` 和 `IPDict.*`；只有解码成功的事件才交给状态机。`tests/discovery/DiscoveryProbe.cpp` 是独立 macOS 测试目标，使用 BSD sockets；未接入 app/core/win7 或正式打包入口。

## 公共 C ABI 与事件

`Discovery.h` / `DiscoveryWire.h` 只暴露固定宽度字段、不透明句柄、固定大小字节数组和显式长度。`LT_DCreate` 的本机 token 是注入的身份依赖，不是生产身份采集方案；固定 token 构造仅位于测试支持头。没有生产命令行/环境变量身份覆盖入口。

`LT_DEvent` 携带 mode（1 ENTRY、2 EXIT、3 ANSWER、4 NOTIFY）、uint32 包序号、对端能力位、68 字节 token、UTF-8 名称/主机名及各自长度，以及真实来源 IPv4/端口。IPv4 是网络顺序四字节，端口为主机顺序；当前不支持 IPv6。地址首字节必须为 1..223，端口非零；本轮不会把消息自报 IPAD/PORT 等字段用于路由。

所有 token 必须为 `LT3-` 加 64 位小写 hex，联系人 ID 为 71 字节的 `device-<hash>`；均无末尾 NUL。名称/主机名各最多 256 字节，检查 UTF-8、拒绝内嵌 NUL；名称、IP 和主机名不作为合并键。该 ID 不提供抗冒充认证。

句柄由库所有，用 `LT_DFree` 释放（NULL 可用），不支持同句柄并发访问。事件输入被复制；联系人/统计/动作输出均为副本，没有内部借用指针。失败的创建、读取、统计、解码和计数输出清零；非法输入和时钟倒退不改变状态。状态模块仅创建时分配一次固定大小内存，后续无动态队列分配；wire 层异常不越过 C ABI。

## 状态和时间规则

- 根时钟由 Create 注入。Tick/Refresh 和可处理的外部事件要求非递减 uint64 单调毫秒数，倒退返回 CLOCK，保持原状态；非法输入/本机事件优先拒绝或忽略，不推进时钟，未知或旧端点退出也不推进时钟。读取 API 无时钟参数，不制造状态变化。
- 直接 ENTRY/ANSWER/NOTIFY 新建或更新同 ID 的名称和来源端点，续租并置在线。不同 ID 即使同名、同 IP 或同端口也不合并，本机 token 的事件返回 IGNORED。
- Tick 在距最后有效输入达到 **45000 ms** 时置离线。发送动作、Refresh 和读取快照不续租；离线联系人保留，新有效事件可恢复。EXIT 不创建联系人，只有当前 ID 的当前端点退出才置离线，旧路由退出返回 IGNORED。
- 首次到期为创建时间加 **1500 ms**；每次周期发现或手动 Refresh 后为当前时间加 **10000 ms**。迟到 Tick 只发一轮，不补发遗漏周期。重复同时间 Tick 不重复排队；手动 Refresh 立即产生动作，不受周期节流。
- 若下次时间的加法会溢出 uint64，停用自动计时器；手动 Refresh 仍可执行，不发生最大时间点的无限定时循环。
- ANSWER 对每设备最多 **10000 ms** 生成一次 ENTRY 反向挑战；ENTRY/NOTIFY 生成 ANSENTRY。为使无 OS 模块确定且有界，本轮以每设备、每种回复类型至少 **1000 ms** 的确定性节流替代上游的随机回复定时器，并抑制最近已回复的同包序号。它是开发模块的保守回复策略，不宣告完整复制 Windows 随机调度。

## 有界资源与动作消费

最多 **512 个联系人**，达到上限拒绝新 ID（LIMIT），仍允许更新已有 ID；无隐式驱逐。手动目标最多 **256 个**并去重，每轮 Refresh 的手动/已知端点并集最多 256 个（手动优先），加一个抽象广播动作，单轮最多 257 个。

待发送动作队列最多 **512 项**，按 mode/广播类别/端点合并。满队列丢弃新动作，饱和计数 `dropped_actions` 可查询；有效事件仍更新联系人并返回 OK。定向目标只产生动作，平台决定如何执行，不存在共享层网络扫描。

`LT_DDrain` 有容量参数，最多消费容量内动作，剩余保留；NULL/0 仅查询长度，不消费。Tick/重复包不无限累积。抽象广播动作的端点为零；**本轮探针始终跳过广播动作**，计入 skipped_broadcast，自动验证不访问用户局域网。

## v1/IPDict 语义支持与拒绝

- v1 使用五个冒号头、首个正文 NUL；mode 取低八位，正文为名称。显式 UTF8OPT 支持 UTF-8；CAPUTF8OPT 的发现扩展按上游规则用 UN/HN 覆盖身份/主机名，ENTRY/NOTIFY 可用 NN 覆盖名称。组名、VS 等不进入本轮联系人模型。
- 旧代码页仅 ASCII 子集可读；缺少可用 UTF-8 表示且含高字节时明确返回 UNSUPPORTED。重复 UN/HN/NN、坏 UTF-8、越界或损坏元数据拒绝。扩展的 IP 字典封装尚未实现，出现 IP: 返回 UNSUPPORTED，不假装已支持。
- IPDict 使用完整且恰好一帧的 datagram，必需 VER=3、PKT、UID、HID、CMD、FLG，NCK 可空，STAT 可选。CMD 必须为 1..4，FLG/STAT 记录为信息，不用来宣告本地能力。自报路由忽略。
- 出现 EB/EK/EI/EF/SIGN/PUBE/PUBN/EC 的签名/密码学字典明确返回 UNSUPPORTED。发现命令的 ENCRYPTOPT/FILEATTACHOPT 等表示对端能力，不表示发现正文已加密；保留为信息，既不因对端宣告这些能力拒绝明文发现，也不作为本地宣告。SENDMSG 等业务命令、未知版本/编码不交给状态机；损坏帧返回 INVALID。
- probe 编码仅宣告 UTF8OPT/CAPUTF8OPT，绝不回显对端 options，也不宣告加密、文件、打印或完整 IPDict 业务消息能力。可编码本轮无加密 IPDict 发现，但不因此宣告能处理加密消息；不修改 Windows 的协商规则。
- 单 datagram 最大 4096 字节。v1 保留其正文分隔 NUL；IPDict 编码不增加缓冲区 NUL。NULL/0 查询编码长度；容量不足 BUFFER 返回所需长度且不写部分结果，其他失败长度清零。

## 运行与自动验证

```bash
bash tools/check-portable.sh
LANTRANS_SANITIZER_FLAGS='-fsanitize=address,undefined -fno-omit-frame-pointer' bash tools/check-portable.sh
bash tools/check-discovery.sh
LANTRANS_SANITIZER_FLAGS='-fsanitize=address,undefined -fno-omit-frame-pointer' bash tools/check-discovery.sh
```

共享入口运行 v1、IPDict、发现假时钟/语义测试和真正 C11 调用程序；Windows 对应 `tools/check-portable.ps1`，不编译 Mac socket 文件。Mac CI 另执行有界 UDP 回环入口。

UDP 自测由父进程创建两个回环 socket（系统分配端口），随后 fork 两个独立进程，各自关闭另一个 socket 并用不同固定测试身份通信。双方同名，分别发送 v1/IPDict，实际数据报触发双向发现、重复去重、资料更新和 EXIT；另外投递坏身份、截断、超过 4096 字节及不支持的消息，确认不更新状态。输出真实 PID、端点、设备 ID、在线变化和收发/拒绝计数。每个子进程最多 950 ms；父进程四秒截止，只在超时/取消时回收自己创建的子进程，不终止其他进程。另有 150 ms 空闲无对端和显式静默目标测试；这些短时测试不是生产 45 秒租期证明，租期边界由共享假时钟单独覆盖。

socket 非阻塞，每轮最多接收 32 个包、发送最多 32 个排队动作，select 等待最多 10 ms；recvmsg 的 MSG_TRUNC 明确拒绝超长 datagram。收到 SIGINT/SIGTERM 后停止并清理；错误明确失败退出。开发程序启动总显示 TEST 标记。

仅供另轮人工配对的显式定向诊断（该命令不在本轮自动执行）：

```bash
build/discovery/discovery-probe --target <明确的IPv4> <端口> [运行毫秒数1..180000，默认90000]
```

任务 4 将手工模式改为默认 90000 ms、最多 180000 ms，显示名称 `LanTrans Mac TEST`，仅接受与指定 IP/端口匹配的有效非 EXIT 回应作为本次证据；无关来源只计数并忽略。自测的 950 ms 子进程/4 秒父进程上限不变。该模式绑定本机临时端口，使用测试身份 1001，无身份覆盖选项；目标必须为显式单播 IPv4，不解析主机名，不扫描、不广播、不改防火墙；无有效回应到期返回 3，取消返回 130（即使此前收到回应）。记录 RESULT 的自然到期/取消/错误原因、实际来源、设备 ID 和计数；前 16 个拒绝包保留状态类别和原始字节，避免无界日志。用法不匹配返回 2；非法地址/数值、自测失败或系统错误明确报错并返回非零。退出 0 仅代表收到目标回应，不代表 Windows 界面确认或双向整体验收。启动器和报告见 `docs/mac-lan-launcher.md`。正式机器身份、跨实体 Windows/Mac 验收、密码学、消息和附件、GUI、打印均不在本项完成声明内。
