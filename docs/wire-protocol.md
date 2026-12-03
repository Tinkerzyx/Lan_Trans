# LanTrans 现有线协议与移植边界

核对源码基线：`ac88d9f`，产品 `0.3.4`。本文记录已核对的行为，不定义新协议。Windows 引擎不变；XML 快照和 `LT_*` 本机 API 均不是网络协议。

## 两条网络编码路径

`upstream/ipmsg-master/src/msgmng.cpp` 的 `ResolveMsg` 首先尝试 IPDict，之后才走冒号分隔 v1 路径。`sendmsg.cpp` 的 `MakeMsgPacket` 在对端宣告 `IPMSG_CAPIPDICTOPT` 且 `cfg->IPDictEnabled()` 为真时选择 IPDict；否则选择 v1。`cfg.h` 将 IPDict 可用性关联到 SHA-256 签名能力。不能把 v1 测试成功当作全部现代 Windows 双端协议已覆盖。

IPDict 入口为 `InitIPDict`、`EncIPDict`、`DecIPDict`、`ResolveDictMsg` 和 `SignIPDict`。已确认字典字段包括 `VER`、`PKT`、`UID`、`HID`、`CMD`、`FLG`、`STAT`、`BODY`、`NCK`、`GRP`、`FILE`；加密/签名字段包括 `EF`、`EI`、`EK`、`EB`、`PUBE`、`PUBN`、`EC`、`SIGN`。任务 2/6 已交付共享基础编解码、签名/加密封装及系统适配，真实 Windows 参考见 `tests/protocol/crypto-reference.md`。任务 7 交付 CHAT DEV 会话，任务 8 已验收一次用户辅助的真实双向加密文本往返；语义/证据分别见 ipdict-chat-contract.md 和任务 8，尚非正式 Mac 产品或完整附件协议。

## IPDict 无加密基础格式（任务 2）

依据 `upstream/ipmsg-master/src/TLib/ipdict.h` 的格式说明，以及 `ipdict.cpp` 的 `pack_content/pack/unpack_core/unpack`、`put_list_core/parse_list_core`、`set_core` 和 `ipdict_pack_int/ipdict_parse_int` 核对实现：

```text
完整帧：IP2:<hex 内容字节数>:<字典内容>:Z
字典内容：key:<hex 值字节数>:<原始值>[:key:<hex 值字节数>:<原始值>...]
列表内容：<hex 元素字节数>:<原始元素>[:<hex 元素字节数>:<原始元素>...]
```

空字典帧是 `IP2:0::Z`；空的裸字典和裸列表是零字节。值的长度允许为 0。值内的 NUL、冒号、`:Z`、无效 UTF-8 均按长度保留，不参与外层分割。整数是可带负号的十六进制文本，字符串为调用者提供的 UTF-8 字节；二进制为原字节。线上没有类型标记，同一段原始值可由调用者明确解释成整数、文本、二进制、裸字典、完整嵌套帧或列表，解析器不猜测值类型或递归扫描任意二进制。

键保持首次插入顺序，不按键排序；构建时覆盖已有键仅更新其值，不改变位置。上游 `pack_size()` 额外预留缓冲区终止 NUL，`pack()` 返回长度不包含它。新接口直接报告线上所需长度，编码不写额外终止 NUL；二进制值中的 NUL 仍属于线上长度。

`shared/engine/IPDict.h/.cpp` 提供 C ABI：

- `LT_IPCreate/LT_IPFree` 管理字典或列表的库所有句柄，`LT_IPParse` 复制输入，调用者可立即释放原输入。只能通过 `LT_IPFree` 释放有效句柄，NULL 可安全释放。
- `LT_IPFind/Count/Entry/Int` 提供显式读取。Entry 的两个字节区间借用句柄内存，在句柄修改或释放后失效；整数读取不改变原始字节。没有 UTF-8 隐式转换、NUL 终止约定或浮点支持。
- `LT_IPPutBytes/PutInt/PutContainer` 为字典 upsert；列表以 NULL/0 键追加。嵌套容器序列化为快照，不保留源句柄引用；之后修改或释放源句柄不影响父级。
- `LT_IPReadContainer` 按指定格式解读某值，返回独立所有的句柄；必须消费该值的全部字节。裸字典、列表和完整帧需分别选择，不能自动互换。
- `LT_IPPack` 支持 NULL/0 缓冲区查询长度；容量不足返回 BUFFER 并报告所需长度，缓冲区不变；其他失败长度为 0。成功只写线上字节。输出不得与容器内部借用内存重叠。
- 解析失败返回空句柄及消费长度 0；读取失败的字节区间、计数、索引、整数输出清零。构建失败保持原容器不变；C++ 异常在边界内转换为状态码，不跨 C ABI。状态为 OK、INVALID、LIMIT、NOT_FOUND、BUFFER、MEMORY。

完整帧解析只消费第一个完整帧，返回实际消费长度，允许输入末尾有 NUL、任意尾字节或连续帧；调用者按消费长度继续处理。裸字典/列表消费整个输入；嵌套帧读取要求消费整段值，不接受尾字节。长度前缀先做溢出和边界检查再访问值，严格校验分隔符和尾标记。

资源限制：每个容器最多 1024 个直接条目，key 最多 256 字节，裸内容/输出帧最大 1 MiB；完整帧输入即使有尾字节，也只对当前帧限制 1 MiB。字典构建按完整帧预算，列表按裸列表预算；超限不修改已有容器。构建嵌套与显式嵌套读取限制根深度 0、最多深度 16；构建记录通过容器接口加入的子树高度。原始 bytes 中可能编码任意嵌套，无法无类型地识别其高度，直到调用者显式读取才逐层计数和拒绝第 17 层。不得把原始值重新作为新根来规避应用的嵌套预算。解析和编码本身均不递归，单个返回句柄的释放责任属于调用者。

与上游的有意差异：

| 项目 | 本轮共享实现 |
| --- | --- |
| 线上重复键 | 拒绝，避免有歧义的字典；上游 set_core 采用后值覆盖且保留首次位置。构建端仍支持明确 upsert。 |
| 非法键 | 空键、NUL、冒号、超过 256 字节均拒绝；不验证 UTF-8，也不强制 ASCII。上游 setter 的约束更宽。 |
| 长度数字 | 仅接受 1..8 位十六进制数字，允许大小写和前导零；拒绝正负号、空白、0x、垃圾后缀和溢出，不复制 strtoul 的宽松解析。 |
| 整数数字 | 可选单个负号后必须全部为 hex 数字，允许大小写/前导零/负零，严格检查 int64 范围；安全支持 INT64_MIN，不复制上游负数取反潜在溢出。 |
| 多余条目分隔符 | 拒绝裸内容最后多出的冒号，空列表元素应表示为 `0:`。 |
| 超限/损坏输入 | 无部分容器输出，不复制上游可能的部分修改或越界行为。 |

八个对照样本的来源和重现命令见 `tests/protocol/ipdict-reference.md`，构造顺序由 `tests/protocol/ExportIPDict.cpp` 定义。`tests/protocol/IPDictTests.cpp` 对每组进行字段/值检查、按同一构造顺序重新编码与原文件逐字节对比；没有修改固定参考 hex。另覆盖消费长度、逐字节截断、确定性字节变异、非法数字/分隔符/重复键、大小与深度边界、借用/复制生命周期和失败输出。`IPDictC11.c` 验证两个公共头的 C11 编译及 C 调用者到 C++ 实现的所有权、长度和 INT64_MIN 回环。

## v1 报文框架（已实现解析子集）

```text
1:<十进制packetNo>:<user>:<host>:<十进制command>:<body> NUL <extension bytes>
```

只分割前五个冒号，正文中的冒号保留。低八位 `command & 0xff` 为命令，其余为选项。首个 NUL 分隔正文与扩展；扩展可能继续含 NUL，例如组名之后的 UTF-8 发现元数据。必须保留实际字节长度，不能用 `strlen` 截断整个数据报。

`MsgMng::MakeMsg` 为发现包追加 `UN/HN/NN/GN/VS` 等元数据，为 ANSENTRY 追加 VS。UTF-8 选项 `0x00800000` 与能力 `0x01000000` 含义不同。原 Windows 实现还支持旧代码页转换，本轮解析器只返回原始字节，不做代码页或换行转换。

`shared/engine/WirePacket.h` 提供初始 C ABI `LT_WireParseV1`：输入指针及固定宽度字节长度，输出数值与字节区间，无分配、无 Windows 类型、无 C++ 对象跨边界。区间借用输入，保留包序号原文（IV 用途）、未知选项及全部扩展。它只是严格的帧解析子集：必须有正文 NUL、非空头字段、uint32 十进制数字，最大 65507 字节；不模仿 Windows 的宽松 `atoi/strtoul` 行为，不验证用户身份或 UTF-8，不解密，不读取 socket，不作为整个协议的入口。

## 发现、身份与回执

任务 3 新增共享发现状态与独立测试探针，其事件映射、限流差异、时钟/资源上限、支持与拒绝的发现编码见 `docs/discovery.md`。它不改变 Windows 产品实现，也不代表生产 Mac 身份或跨实体机器互通已完成。

| 命令 | 低八位值 | 已核对行为 |
| --- | --- | --- |
| BR_ENTRY / BR_EXIT | 1 / 2 | 上线发现 / 离线 |
| ANSENTRY / BR_NOTIFY | 3 / 4 | 上线回复 / 资料通知 |
| SENDMSG / RECVMSG | 0x20 / 0x21 | 消息 / 回执；回执正文为原包序号十进制文本 |
| GETFILEDATA / GETDIRFILES | 0x60 / 0x62 | TCP 文件 / 目录请求 |
| GETPUBKEY / ANSPUBKEY | 0x72 / 0x73 | v1 公钥协商 |

默认 UDP 与 TCP 端口为 2425。设备用户名为 `LT3-` 加 64 位小写十六进制；本地联系人 ID 为 `device-<hash>`。见 `core/DeviceIdentity.cpp`：Windows 以规范化 MachineGuid、可用的 SMBIOS UUID 和域分隔材料计算 SHA-256；机器原值不上网。Mac 已有 `platform/macos/MacIdentity.*` 机器 UUID 提供器，采用独立 Mac 域材料，见 `docs/macos-identity.md`；任务 5 两次真实身份定向配对通过，正式客户端仍未建立。固定测试身份不成为生产设置，该身份不等于认证。

`core/EngineService.cpp` 和 `tests/discovery.py` 约定：同设备改 IP、端口、名称仍保持一个联系人；同名不同 ID 不合并；旧端点退出不覆盖新路由；排除本机 ID；约十秒探测，45 秒无数据置离线，ANSENTRY 反向挑战限频。上述是现有 Windows 行为，本轮解析器没有实现发现状态机。

## v1 加密合同（源码与 Windows 测试证据）

参考 `MsgMng::MakeEncryptMsg/DecryptMsg` 与 `tests/integration.py::encryption_test`：

- 公钥响应正文为 `<hex capabilities>:<hex exponent>-<hex modulus>`。
- 测试覆盖的能力组合为 RSA-2048 `0x4`、AES-256 `0x00100000`、packet-number IV `0x00800000`、Base64 `0x01000000`、SHA-256 签名 `0x40000000`。这些是加密能力字段，不能与同值命令选项混用。
- 加密正文为 `<hex capabilities>:<wrapped session key>:<ciphertext>[:<signature>]`。Base64 由协商决定，源码另有 hex 路径。
- 独立 Python 对端验证 RSA PKCS#1 v1.5 密钥封装、32 字节会话密钥、AES-CBC 与 PKCS#7 填充；IV 在该能力组合下为包序号十进制 ASCII，后补零到 16 字节。
- 无附件时签名覆盖含末尾 NUL 的 UTF-8 明文，RSA PKCS#1 v1.5 / SHA-256。源码在扩展加密时把附件列表 NUL 等加入明文及签名范围，不能把所有密文都解码成单个字符串。
- Windows CryptoAPI 的 RSA 字节顺序适配由源码处理；Python 测试验证线上 Base64 RSA 结果可直接用于标准 RSA 操作。新实现不得再无条件反转线上 RSA 字节。

v1 合同仍由既有集成测试验证。新提供的 `tests/protocol/crypto-reference.txt` 专门覆盖 IPDict：RSA-2048 PKCS#1 v1.5/SHA-256 签名完整无 SIGN 帧、AES-256 **CTR**、随机 IV、无填充，算法/字节顺序与负样本说明见同目录 crypto-reference.md。不能把本节 v1 CBC/包号 IV 套用到 IPDict。Mac 加密模块尚待任务 6 实现；现有 Windows 原生方法通过独立参考工具运行，不要求 Mac 运行原生 DLL。

## 附件、图片与目录流

`ShareInfo::EncodeMsg`（`share.cpp`）将附件列表放在正文 NUL 后：

```text
<decimal fileId>:<filename>:<hex size>:<hex mtime>:<hex attributes>:[extensions:] BEL
```

注意 offer 的 fileId 是十进制；TCP 请求中的原消息 packetNo、fileId、offset 是十六进制。`GETFILEDATA` 正文为 `packet:file:offset:`；`GETDIRFILES` 为 `packet:file:`。普通文件回应是实际文件字节，不是 XML，也不能假设一次 TCP read 收完。

目录流由 `mainwinfile.cpp::MakeDirHeader` 产生：头部以四位 hex **字节**长度开头（长度包含这四字节），之后是 `:name:hex-size:hex-attributes:` 和可选时间扩展。普通文件头后紧接 size 字节内容；属性低八位 2 为进目录，3 为返父目录，1 为普通文件。必须支持空文件、空目录、嵌套中文路径、分片头和分片内容；不能以字符数量计算中文头长度。路径安全、完整流状态机、扩展字段及错误截断样本尚待迁移测试覆盖。

`core/EngineService.cpp` 的图片意图位是 **文件属性** `0x01000000`，与命令和加密字段同值位无关。图片仍走普通附件/TCP 路径，生产策略限制为一个不超过 50 MiB 的 PNG/JPEG/GIF/BMP；普通文件即使扩展名为 PNG 也不自动视作图片。目录大小在当前 Windows 版本中为递归逻辑总字节数。加密扩展协商可能把附件列表包入密文，不能总从外层 NUL 后寻找列表。

## 可重复检查与未覆盖范围

```bash
bash tools/check-portable.sh
LANTRANS_SANITIZER_FLAGS='-fsanitize=address,undefined -fno-omit-frame-pointer' bash tools/check-portable.sh
```

`tests/protocol/v1-packets.txt` 为从现有编码规则和独立对端测试构造的七个固定 hex 样本，**不是 Windows 抓包**：发现、多 NUL 元数据、中文表情/冒号/换行、回执、图片 offer、文件请求、目录请求、uint32 边界。C++ 测试还验证逐字节截断、坏数字、溢出、空字段、空指针和失败输出清零。检查不依赖完整 Xcode。

同一检查入口还运行八组 Windows 上游 IPDict 基础向量与 C11 调用测试。共享实现已有基础编解码、发现、密码学与文本会话；Windows 参考和 Mac 反向输入由 tests/export-crypto.ps1 验证，附件目录流向量后续独立安排。任务 4/5 的真实双机定向发现/重复启动身份及任务 8 一次真实双向加密文本已验收；广播、长期恢复和真实文件互传仍未验收，不宣告协议合同已全部完成。

## B3B2B原Mac内核接线证据

发现/公钥交换仍沿用现有v1：GETPUBKEY mode0x72 body为hex能力；ANSPUBKEY mode0x73 body为`cap:10001-`后512个hex模数字符（RSA2048），已有codec现由ChatStore辅助函数供旧MacSession及原内核适配共用。新适配仅声明原chat能力0x40500004/发现0x03c00000，接收兼容Win完整能力额外位，不据此开放其他套件/文件。来源端点取实际recvfrom，发现和key reply不是认证消息，仍走明确指纹确认。

原UDP收包/同socket pump已以临时回环对端验证密文、既有Chat语义、同封装重试及v1 receipt，不改变其wire字段。LT_ChatPendingUntil是本地只读C接口，控制队列/租约期限也只在本地；不把它或160字节peer快照作为网络格式。公开生产Start未开启，证据与未测边界见 [B3B2B回执](reviews/task-013e2b3b2b-discovery-pump.md)，不是实体Windows/Mac通过。

### 13E2B3B2C3 发现生命周期复用

原内核适配复用已有共享Discovery的10秒ENTRY刷新/45秒离线及来源匹配EXIT，wire仍v1 mode1/2/3/4，发现能力0x03c00000、离开选项0x100，GETPUBKEY/明确指纹门槛不变；运行时profile/away用mode4，不追加新字段。发现presence不是认证或Chat configured。正式Stop同原fd最多48个去重目的地MSG_DONTWAIT尽力EXIT，无送达保证。接收200包/秒全局、160包/秒每IPv4及64来源表是本地资源策略，不是网络协议字段；C快照616/24字节同样只属于本地ABI。真实测试只loopback，不宣告当前Windows GUI/LAN互通。

### B5B2本地附件事件

附件offer/ACK仍走既有FileWire/IPDict和MacFiles密码学。新Facade V2 kind7/file_event的JSON仅为本地元数据（64位整数用十进制字符串），不是网络协议或UI XML；无新增wire字段。本轮附件激活仅测试入口，正式仍chat-only，不把本地路由测试当新产品文件互通验收。

## 13F3-D5 Mac 实际能力发布

Mac presence 的 `FILEATTACHOPT=0x00200000` 和 `CAPFILEENCOPT=0x00040000` 必须随真实文件 listener/key/lane 就绪状态发布，不以已发现或已认证聊天替代。当前每个 runtime 只准备一个选定 peer 的文件 lane；公告不是身份授权，入站仍需同端点、已固定 key、checked context 及单次 offer grant。未准备/失败/撤销后不声称就绪；ENTRY/ANSENTRY/NOTIFY 共用声明，EXIT 不声明文件能力。
公钥回复复用已有 `0x41d00004`，包含 RSA2048/AES256/SHA256、IPDict CTR、packet-number IV、base64。Windows 原 `recvdlg.cpp` 根据 CAPFILEENC 和公钥 PACKETNO_IV 等能力决定普通文件的加密 GETDIRFILES；缺任一位可能选择当前 Mac 严格解析器不支持的请求。修复声明与已实现能力的一致性，不放宽加密请求/正文门槛。实现与证据边界见 [能力修复审阅](reviews/task-013f3-file-capabilities.md)。
# 在线可见性（13E2B7）

在线／隐身复用已有v1 ENTRY(1)、EXIT(2)、ANSENTRY(3)、NOTIFY(4)，不增加网络字段。隐身发best-effort EXIT并停止本地在线presence及回复，仍接收其他端presence；恢复在线重新ENTRY。该状态与away(0x100)不同，不用“离开”模拟隐身。本地LT_ICSetVisible不是网络协议。已有历史保留与在线绿点刷新由接收端原EXIT/离线策略实现，须Windows审阅和实体核验；公钥/已有认证业务不等于网络匿名。
