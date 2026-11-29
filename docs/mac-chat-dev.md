# Mac CHAT DEV 文本聊天

任务 7 新增 `tools/Start-Mac-Chat-Test.command`。名称为 **LanTrans Mac CHAT DEV**，是可参与的终端开发入口；旧 TEST/REAL DEV 发现入口保持原义。没有正式 GUI、附件、图片、打印、安装包或发布更新。Windows 产品版本及核心不改，本项不发布新产品版本。

## 诊断与恢复（任务 9）

可使用 `/status` 查看阶段/计数、`/help` 查看帮助；等待首次确认时这些命令不表示同意或拒绝。空行不发送，超过 16 KiB 的输入丢弃当前行后可继续。新报告 schema_version=2 将背景流量与拒绝分开，并保留阶段耗时及最多 32 条不含身份/正文的事件；详见 [报告原因表与受控恢复](chat-diagnostics.md)。同存储正常重启保留公钥与固定信任；同端点同公钥对端恢复后可发新消息，旧失败消息不复活。无自动换钥、端点迁移或无缝恢复承诺，用户本轮无需重复实机测试。

## 派发端审阅后的操作卡

此操作卡供 Windows Agent 接收代码后安排真机验证；自动回环通过不等于实体双机成功。

任务 7 代码已由派发端接收；当前真实测试按 [任务 8 操作卡](tasks/task-008-real-chat.md) 执行。Windows 双击 `tools/Start-Windows-Chat-Test.cmd`，会显示本机 IPv4 和正在运行客户端的公钥指纹；与 Mac 的 64 字符 SHA-256（PKCS#1 DER）逐一核对后再输入 yes。指纹工具仅读取公开公钥，不读取私钥/配置。若首次确认尚未操作，保持未观察状态。

1. 两台机器同步同一提交。保持 Windows LanTrans 正常运行，先结束此前 Mac 发现探针以释放 2425；工具不会关闭其他程序或改防火墙。
2. 在 Mac 双击 `tools/Start-Mac-Chat-Test.command`，填写 Windows Wi-Fi/以太网的 IPv4。启动器自动构建，只使用 CLT/系统框架，不要求用户安装 Python、额外密码学库或输入编译命令。
3. 首次显示对端公钥 SHA-256 指纹和首次使用信任说明。核对后明确输入 `yes` 才保存并允许聊天；其他输入、EOF 或 Ctrl+C 均不会伪造接受。公钥交换未签名，首次使用信任不等于已认证硬件身份。
4. 出现 READY 后输入一行中文/表情文本，观察待发和送达。在 Windows 联系人中向 `LanTrans Mac CHAT DEV` 发送一条，核对 Mac 收到文本。送达是未签名 v1 传输回执，不代表已读或密码学收件证明。
5. READY 后 `/quit` 正常退出；READY 前退出记 quit_before_ready/3（未完成），Ctrl+C 取消为 130。默认最多 10 分钟，程序硬上限 15 分钟。保存 `build/chat-test-*/report.txt` 和 `launcher.txt`，由 Windows Agent 分别记录两端 UI 的用户观察；自动计数不能代替 Windows 窗口观察。

端口占用、密钥损坏、权限错误、同 ID 换钥会明确失败；不会自动降级为明文，不会自动覆盖开发密钥。此类错误先交给 Agent 审查，不能靠删除存储或反复接受新指纹冒充连续身份验收。

## 分层与 C ABI

`shared/engine/Chat.h/.cpp` 只处理一个已信任对端的文本消息、待发、回执、去重及事件，复用任务 6 Seal/Open。`platform/macos/ChatStore.*` 管理文件与系统密钥；`ChatDev.cpp` 负责终端、指定 IPv4 的 UDP 和协商。共享代码不包含 Apple 类型、终端文案或文件操作。

Create 复制本地/远端 LT3 token、host 和固定 source endpoint；借用双方 key handle，必须活到 Free 之后。身份来自平台生产提供器，不由共享状态机产生。包号随机初值由平台安全随机源提供，范围 1..INT32_MAX，消息与回执递增，耗尽后停止而非复用。实例单线程使用，无隐式墙钟或后台线程。

Send 复制 UTF-8 文本并 Seal 一次，缓存相同 PKT/封装。Tick 根据调用方单调毫秒时间在 1/3/7 秒重试，含初发最多四次；10 秒失败。错过多个重试时点只补一次，不在同一时刻突发补齐；已过 10 秒的回执不能抢在 Tick 前完成旧消息。待发最多 64。端点不可变，因此回执匹配的是原发送时的端点、固定 peer ID 和正文十进制原 PKT，而非回执头自身的包号。

Receive 仅在 Open 使用固定公钥成功后解析内层：VER=3、CMD=0x20、PKT=1..INT32_MAX、UID 精确相等、HID 非空 UTF-8 且最多 256 字节。FLG 必须含 SENDCHECK/UTF8/ENCRYPT，只允许可选 CAPUTF8（真实 Windows EngineService 会携带该位）；拒绝其他选项及控制/附件/图片命令。只接受最小字段及 Windows InitIPDict 的 DATE/CVER/GRP/NCK/STAT/EXST、签名字段，非 BODY 字段最多 256 字节。BODY 最多 16384 字节，严格 UTF-8，允许空值/LF/中文/表情，不允许嵌入 NUL。终端显示另去掉危险 ASCII 控制字节（保留 LF/TAB），不改变验签数据。

去重按该会话固定 `(ID,PKT)`，最多 512 条，保留 10 分钟；相同 signed 内容只显示一次但再次回执，不同内容报冲突且不回执。满缓存拒绝新入站，不驱逐仍有效条目来伪称完整抗重放。缓存仅在内存，重启后不保留，因此不是持久防重放方案。

事件最多 256，分为待发送 datagram、已验签正文、待发、送达、超时。Peek 是不推进/不消费的快照，NULL/0 查询长度；Consume 显式移除队首。短缓冲返回精确所需长度，不交部分内容、不消费事件；失败清零 header/输出缓冲（最多 60000 字节），BUFFER 的 written 为所需长度。队列满时明确拒绝，不无限累计。状态快照不推进时钟；输入和输出均由调用方管理，输出不与输入重叠。C++ 异常在共享边界捕获；内部正文/缓存释放清零，调用方负责成功输出的清理。

## 密钥和持久化

新增 `LT_MacCryptoKeyGenerate` 使用 Security `SecKeyCreateRandomKey`（RSA-2048），导出/导入后仍核对指数 65537 和模数。`LT_MacCryptoKeyExport` 返回规范 PKCS#1 DER（显式公/私钥选择及长度查询），私钥导出缓冲由调用方负责清理。系统生成、导入或随机失败都明确失败，无默认测试密钥、软件密码学替代或弱随机回退。

生产路径固定由当前 uid 的系统 passwd home 拼接 `Library/Application Support/LanTransDev`，不从 HOME/CLI/环境读取身份或密钥覆盖：

- 目录与 trust 子目录严格当前 uid、0700；私钥、public DER、pin 文件严格当前 uid、0600、普通单链接文件。拒绝符号链接、损坏 DER、不安全权限（含额外特殊权限位）。逐路径使用 no-follow directory descriptor，读写用 openat。
- 首次创建目录才允许生成 `private.der`；已有目录缺少私钥立即失败，不静默生成另一个身份密钥。私钥和真实硬件 UUID 均不上 Git/日志。
- 同一稳定 peer ID 的公钥保存为 `trust/<token hex>.der`；根目录的 `peer-<token hex>.der.pin` 仅记录该公钥 DER 的 SHA-256。固定项匹配后再启动聊天，同 ID 不同公钥阻断；缺失/损坏公钥或 pin 不退回首次信任。
- 临时随机文件采用 O_EXCL/0600，写完 fsync，以同目录 linkat 创建目标（禁止替换）后 unlink 临时文件并 fsync 目录。pin 先保存，公钥随后保存；中途失败保留明确的不完整状态，后续拒绝，不能自动接受另一个公钥。没有“覆盖修复”路径。

该文件存储是隔离开发方案，不是正式产品的 Keychain/分发方案；没有第二套密钥持久化后端。系统 SecKey/不可变 CFData 内部副本由 SDK 管理，不能宣称可清除；可控私钥导出和共享临时内存经不可优化清除后释放。

## UDP 与退出

生产仅向用户选定的单播 IPv4:2425 定向发现，不扫描/新增广播。绑定 2425 不启用共享端口，不关闭无关进程。先验证实际来源的发现身份/能力，再处理 0x72/0x73；仅 CHAT DEV 声明已实现 UTF8/CAPUTF8/ENCRYPT/CAPIPDICT。公钥能力检查所需 RSA2048/AES256/SHA256 位，接受额外能力位和大小写十六进制；EF 仍只用精确 CTR 套件。GETPUBKEY/发现回应限频，不形成公钥往返风暴。

socket send/receive buffer 显式设置为 131072，以支持超过系统默认单包发送缓冲的大正文。recvmsg 使用 60001 字节独立缓冲，检查 MSG_TRUNC、长度及来源，超过 60000 拒绝；不复用发现的 4096 字节限制。select 最多等待 50ms，每轮同时处理 stdin 和一个 datagram；有效来源每秒超过 200 包进入丢弃/短暂退让。错误计数有界运行期内累计，系统 socket 错误达到 20 次结束。

SIGINT/TERM/HUP 退出 130，EOF 视为取消；/quit 正常退出，未发现/未就绪自然到期退出 3。到期退出 0 只说明已建立开发会话，不等于双方已经交换消息。报告区分发现、交换、信任、已验签入站、正确回执、重复、冲突、拒绝、超时、待发与错误。报告不保存私钥、会话密钥或正文，stdout 中收到的文本供用户实时观察。

## 自动检查及未覆盖范围

```bash
LANTRANS_CRYPTO_PYTHON="$PWD/build/crypto-python/bin/python" bash tools/check-macos-chat.sh
LANTRANS_SANITIZER_FLAGS='-fsanitize=address,undefined -fno-omit-frame-pointer' \
  LANTRANS_CRYPTO_PYTHON="$PWD/build/crypto-python/bin/python" bash tools/check-macos-chat.sh
```

Python 仅供独立自动对端/oracle，用户启动器只调用 bash/Apple C++/系统框架。检查构建两种可执行文件：实际 `chat-dev` 没有测试 root/token/port 参数；独立 `LANTRANS_CHAT_TEST` 目标才接受这些内部测试参数，限定回环。全部生成密钥与 trust 测试放临时目录，不操作真实用户开发存储。

覆盖假时钟、重试封装相等、10 秒失败/迟到回执、未知包/错误身份/来源、去重/冲突、队列/包号/正文预算、短缓冲和非消费快照；真正 C11；独立 Python 的 Windows 风格字段/完整能力/大小写公钥、双向中文/表情/LF/16KiB、丢首回执、坏签名/模式/附件/来源/UTF-8、超限/截断包；系统密钥跨重启、拒绝/取消信任、换钥、损坏/权限/符号链接/丢失数据；两个实际 Mac 进程双向明确确认和聊天回执；启动器输入/构建失败及生产拒绝测试覆盖参数。Windows CI 原真实引擎 `tests/ipdict_chat_pair.py` 保留为独立协议对照，不由 Mac 自编码回环替代。

没有自动观察原生 Finder 双击/Terminal 交互，继续遵守工具对 Terminal 的访问限制。没有连接用户此前的 Windows IP、执行实体双机聊天、读取 Windows UI 或宣告正式 Mac 产品完成。任务回执供派发端先接收审阅，再安排一次用户真机双向文本验证。
