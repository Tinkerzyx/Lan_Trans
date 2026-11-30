# LanTrans 原生 Mac 聊天、文件与图片应用

任务 12 在同一个 SwiftUI `LanTrans.app` 中完成连续文件授权修正，并加入图片专用发送、接收与安全预览；保留双向加密单文件选择、保存、进度、取消及错误。当前为 Apple Silicon 本地开发版：一个手动 IPv4 对端，使用相同真实身份、密钥、pin 和聊天内核；不是正式发布或完整客户端。目录、拖放、打印、磁盘历史未实现。

## 产物和使用卡

```bash
bash tools/build-macos-app.sh
```

普通产物为 `build/macos-app/LanTrans.app` 和 `build/macos-app/LanTrans-macOS.zip`。构建需要已有 CLT/Swift/SDK；**使用构建后的 app 不需要 Terminal、Python、Node 或编译工具**，可以复制到含中文/空格的目录后打开。zip 用系统 ditto 保留可执行权限，CI 同样上传普通 zip artifact；不把 build/ 应用或用户材料提交 Git。

当前先执行12D材料准备，不启动客户端或提前进行12E/12F。后续接收后的一次900字节JSON复测及待填结果见 [GUI验收操作卡](gui-acceptance-card.md)，使用同源码CI的Windows验收artifact和Mac普通zip；若Windows启动脚本被现有策略拒绝就停止，不改策略或换入口。以下完整操作卡保留作后续矩阵参考，当前各实机项均未执行：

1. Windows 从托盘退出旧实例后双击 `tools/Start-Windows-Gui-Test.cmd`，启动当前明确的 GUI 测试构建；Mac 双击 `LanTrans.app`，填写 Windows Wi-Fi／以太网 IPv4，点击“连接”。无需用户运行编译或开发测试命令；旧终端探针应退出以释放 2425。
2. 首次出现“核对首次连接的公钥”，逐一对照 Windows 指纹入口显示的完整 64 字符。可“复制指纹”，一致后才点“核对一致并接受”；也可“拒绝”。已有同 pin 无须重复确认，同身份换钥阻断。系统权限由用户正常选择。
3. 状态为“已连接”后，编辑中文、表情和多行文字，点击“发送”；回车只换行。双方各发一条，观察消息“送达”（传输确认，不是已读）。Windows 看到 GUI 名 **LanTrans Mac**，CLI 旧名 **LanTrans Mac CHAT DEV**；名称不是身份主键。
4. Mac 点“选择文件…”，选一份普通文件后“Open”。Windows 接收并保存，对照文件内容。Mac 文件卡显示等待、实际字节进度，最后“已发送（无对方落盘确认）”，不宣称对方磁盘已保存。取消选择面板不会发送文件。
5. Windows 发一份普通文件，Mac 收到名称/大小卡片后点“保存文件…”，选择本机可写位置和**未存在的新文件名**，点“Save”。保存面板取消会保留待收卡片；“拒绝”结束本次接收。程序不覆盖已存在的文件，即使保存面板选择 Replace 也会报保存失败。
6. 接收完成显示“已保存”；对照双方内容。空文件同样需要授权并正确消费文件头；通过“选择文件…”发送的普通图片仍是普通附件，不显示图片预览。可在传输中点“取消传输”，期待“已取消”且没有残留最终文件/本次 `.part`。网络中断/超时/源文件变化会明确失败，可重新选择并发新 offer。
7. 每会话同时一份普通文件；传输中仍能发文字。运行上限 64 GiB，**实际内容测试最大 64 MiB**，大于 4 GiB 目前只验证元数据和 uint64 边界。拒绝目录、符号链接路径、含冒号/斜线/反斜线/`..` 等歧义 basename；不做断点续传、拖放或多文件排队。
8. 点“诊断详情…”可查看/导出去身份、路径、名称及正文的计数和阶段。断开后可重连；关最后窗口或 Cmd+Q 断开退出，最小化继续。GUI 无十分钟上限。窗口仅保留最多 500 条/8 MiB 文字和 100 张文件卡，没有磁盘聊天历史。

本卡不代表已经完成实体 Windows/Mac GUI 文件或聊天验收；派发端负责接收后组织两机窗口操作。真实 Finder 双击手势、IME 组合态和系统权限现场仍未测。

## 架构与 ABI

- `macos/SessionTransport.swift` 在私有串行 DispatchQueue 调用窄 C ABI，复制事件数据后回主线程；`ChatModel.swift` 在 MainActor 更新联系人、草稿、消息和状态，SwiftUI 视图只处理界面。没有 CLI 子进程或 stdout 解析。
- `platform/macos/MacSessionEngine.cpp` 是从原 ChatDev.cpp 提取的终端无关存储/UDP/协商/信任/Chat/诊断逻辑。薄 `ChatDev.cpp` 仅处理 stdin/stdout、命令和测试时限，保留任务 7–9 的入口与回归。两端使用同一份网络/密码学/会话实现。
- 每个 opaque `LT_MSession` 有一个后台串行 worker 独占 UDP、Store、key、Chat；文件另有独占 TCP/文件句柄的串行线程，保证磁盘 I/O/等待不拖住文字心跳。文件线程退出并 join 后才释放借用密钥。调用方入参立即复制，命令最多 64/1 MiB，事件最多 128/4 MiB，满时明确结束，不无限累计。实际收发仍是原固定目标、验签后投递及有限重试/去重，没有协议降级。
- C 头 `MacSession.h` 只含固定宽度字段、显式字节长度和不透明 handle：Create、Connect、Trust、Send、Disconnect、File、Status、Peek、Consume、Free。无 Apple/C++ 对象，没有私钥/身份/存储覆盖参数。name 仅为显示资料，report_path 仅为诊断位置。
- Connect 生成递增 generation，后续确认/发送/断开须匹配；重复活动连接返回 BUSY。事件带 generation 和独立 sequence，Peek 只复制，Consume 必须匹配队首 sequence，Swift 不持有临时 C 指针。旧事件/旧确认不能改变新连接。
- 释放请求不阻塞 UI；worker 保持自身共享所有权直到清理。网络 select 最多 50ms，已绑定端口在清理时关闭；系统密钥生成/磁盘调用不被强制中断，取消后其结果丢弃，不再开始后续会话。新连接须等旧连接 Closed，避免双重绑定。Free 后不能再使用原 handle，Swift close 可重复调用。
- 应用退出等待 Closed 后结束，主线程不同步等待磁盘/网络；最长五秒后结束进程。极端系统调用阻塞时不承诺完整报告，须按 report_complete/实际退出状态判断。已测试正常连接、准备中取消、重复连接、过期确认、旧事件、关闭与端口释放。

GUI 沿用真实 MacIdentity 与严格 `~/Library/Application Support/LanTransDev` 的同一私钥/pin。**日志目录先建在 Caches，不预创建密钥根**，保持 Store 用根是否首次创建来区别首次初始化/私钥丢失的规则。GUI 报告位于当前用户 `Library/Caches/LanTrans/Chat/<随机运行目录>/report.txt`，不依赖 repo cwd 或可写 bundle；同一窗口重连报告反映最新连接，不新建聊天正文历史。

## 构建、版本与品牌

当前 CLT 的 Swift 6.4.2/SDK 27.2 已实际构建；使用 `-target arm64-apple-macosx12.0`，SwiftUI/API availability 由编译器核对。最低构建目标 12.0 不等于已在所有 macOS 12 设备验收。SwiftUI 的部分新 SDK State 宏插件在独立 CLT 中不可用，因此用已有 ObservableObject/@Published UI 状态，不安装完整 Xcode/第三方框架。

唯一版本源 VERSION.txt 在构建时写入 bundle 的 CFBundleVersion/CFBundleShortVersionString，标题从 bundle 读取并严格为 `LanTrans Ver. <version>`。本轮不发布或擅自升版。稳定开发 bundle ID 为 `com.tinkerzyx.lantrans.dev`，含本地网络用途说明。

官方 `assets/LanTrans.ico` 七帧原文件保持不变，系统 AppKit 读取并派生 iconset/icns 到 build/；Finder/Dock/应用内使用同源品牌，不重绘。正常 bundle 仅含 executable、Info.plist、icns、BSD 上游通知及签名资源；不含测试密钥、用户存储、日志或编译缓存。正常 Mach-O 只链接系统库/框架，LC_RPATH 为 `/usr/lib/swift`，不依赖本机 CLT、build 或 sanitizer runtime。保留上游 readme 的完整版权/许可文本。

使用本地 ad-hoc 签名，仅为开发运行，不配置付费账户、不发布 release、不公证或提供安装更新，不宣称完整 Gatekeeper/分发验收。普通 app/zip 与 sanitizer 输出目录分离，zip 只取普通构建。

## 自动检查及原生观察

```bash
LANTRANS_CRYPTO_PYTHON=/path/to/development/python bash tools/check-macos-app.sh
bash tools/check-session-lifecycle.sh
LANTRANS_SANITIZER_FLAGS='-fsanitize=address,undefined -fno-omit-frame-pointer' bash tools/check-session-lifecycle.sh
LANTRANS_CRYPTO_PYTHON=/path/to/development/python bash tools/check-swift-model-sanitizers.sh
```

独立 `LANTRANS_CHAT_TEST`/`LANTRANS_GUI_TEST` 目标允许自建回环/临时存储配置，只用于自动检查和合成 UI 对端；正常 bundle 不含测试构造符号或测试配置入口。测试通过实际 Swift Transport/Model→C Session 完成协商、测试策略下明确确认、双向中文/表情/LF、相同封装重试、去重、断开重连和持久公钥；模型还覆盖草稿、错误/送达/超时状态、名称与主键、500 条限制、准备中取消、旧确认/事件和退出。真正 C11 验证句柄、复制事件、重复连接、过期确认；C++ 测量 Free 非阻塞与随后端口释放。原 CLI 全套也通过提取后的同一桥接层。

本机通过原生 UI 工具实际打开了应用：观察标题/图标/空状态/非法 IP 提示；在独立合成回环测试 app 中点击拒绝和接受公钥，粘贴中文/表情/多行、点击发送、看到真实入站及待发→送达、断开/固定公钥重连，并执行原生 zoom/minimize/Raise、关闭最后窗口/Cmd+Q。浅色外观在独立测试 app 内设置，不修改用户全局主题。普通 app 复制到 `build/App Copy 中文/LanTrans.app` 后也通过原生路径启动观察。

截图和观察索引位于 `build/macos-task10-9609273/`；下图为**独立加密合成回环对端，非真实 Windows 用户会话**：

![原生聊天窗口的合成回环验证](images/task10-native-chat-synthetic.png)

直接 Finder 双击手势、真实输入法选字组合态、macOS 本地网络授权现场、Windows 实体 GUI 往返、所有系统版本/睡眠/换网/长期行为未在本轮验收；不将 headless/model 或合成窗口观察替代这些结果。首轮以发送按钮避免选字回车误发。完整命令/退出码、源码/CI 和未测范围见任务 10 handoff。

## 单文件协议、磁盘与资源边界（任务 11）

共享 `FileWire.h/.cpp` 提供真正 C11 可用的有界单文件授权状态（代号/transfer/offer/FI/时限/一次消费/offer 内重放检查）及 UTF-8 basename、uint64 元数据、严格 0x60/0x62 请求和单文件头校验。`MacFiles.cpp` 提供系统 CBC 请求解封装/验签、TCP、固定 32 KiB 块流式 I/O；不整文件读入内存。新 `LT_CSealFile` 仍用原 IPDict 签名/CTR 套件，只为文件运行时声明完整 EC=0x41d00004；旧 Seal/参考样本保持 0x40500004。CLI 默认不开文件能力，GUI 沿同一个 session 启用。

Mac 收 Windows offer 后由用户选位置，发送现代已签名加密 0x60，空文件用 0x62；Mac 发送兼容实际 Windows v1 RSA/AES-CBC/base64/SHA256 0x62，并兼容现代 IPDict 0x60/0x62。v1 严格 canonical decimal packet、完整 NUL/PKCS7/能力/签名、公钥与 pin、peer/offer/FI/offset=0、重放序列全通过才读源文件；匿名/未知钥/错签/明文/换 peer/错 FI/过期或消耗授权无数据返回。头与内容共用同一个 CTR 状态，初始 IV 为请求十进制 packet 补零，大端进位；空文件先校验头。此兼容 CTR 文件体**没有 MAC/内容签名**，本机 SHA-256 对照不等于线上完整性认证，不能检测任意内容篡改。

每会话一个活动授权，等候总时限 120 秒，连接/流空闲 10 秒；失败、取消、拒绝或完成后授权消耗，重发要新 offer。命令/入站文件队列上限 64/1 MiB，通知最多初始加三次重试；当前 generation 入站/出站历史各最多 4096 个 offer，标识不复用、不淘汰后重收；达到上限明确要求重连，文件卡 100；进度按 100ms 合并，带 generation/transfer ID，旧回调不落入新会话。正常文件 CTR 上限 64 GiB+8 KiB 头，普通密码学帧的 60000 字节上限不放宽。窗口退出异步等待，系统磁盘/密钥操作无法硬中断的原边界仍适用；强杀/断电的遗留清理不作通过声明。

源用 O_NOFOLLOW 打开普通文件并保留 fd，传输前/逐块核对 size/mtime/ctime，变化/截短中止。目的目录通过逐段 openat/O_DIRECTORY/O_NOFOLLOW 固定，不跟随任何路径分量的符号链接；选择面板需选实际路径。临时同目录 `.LanTrans-<随机>.part` 以 O_EXCL/0600 创建，逐块写入并 fsync，核对自有 inode 后 linkat 提交（现存目标，包括传输中新出现的目标，均不能覆盖），删除本次自有临时项。错误路径不删除既有目标；不承诺断电后的目录项持久性或抵抗拥有同一用户权限的恶意本地进程。

导出报告只加脱敏文件阶段/原因、已发送/已保存/失败/取消及完成字节计数，不含传输 ID、名称、路径、正文、地址、密钥。计数是当前连接的内存快照；断开报告的原 schema 2 持久格式保留，文件计数需在窗口内导出，不新增路径/文件历史落盘。

`check-macos-app.sh` 已包含 `check-macos-files.sh` 的实际 Swift→C→独立 TCP 密码学对端联动；`check-macos-file-sanitizers.sh` 单独对同一联动运行 C++ ASan/UBSan 与 Swift ASan，不使用或打包 sanitizer app。覆盖 0/17/65537/64 MiB 双向 hash、v1 CBC 和 IPDict 请求、分片/连续 CTR、拒绝错误身份/FI/offset/签名/钥/明文和重放、源变化/目录/符号链接/上限、保存重名与竞态/EOF/坏头/取消/超时/拒绝/断开，以及传输中的文字送达。可单独运行这两个入口，普通 app/包仍由原脚本生成。

本机已在原生测试窗口实际点击选择/取消选择、发送、打开/取消/确认保存、观察真实 32768/1048576 进度、取消及截断失败，保存文件与独立对端 hash 一致，取消/失败无最终文件和 .part。以下为**合成回环对端，不是实体 Windows 证据**：

![原生单文件完成、取消和失败](images/task11-native-files-synthetic.png)

原始窗口/对端索引在 `build/macos-task11-d74292b/`；真实 Windows DLL 交叉接收/实体两机由派发端负责，新代码的 CI、资源限制与未测范围见 handoff 任务 11 节。

## 图片操作、限制与观察（任务 12）

连接后点“发送图片…”，在原生选择面板选择 PNG/JPEG/GIF/BMP。程序在后台核对真实内容类型并生成缩略图，再发送带图片意图位的附件；须非空且不超过 50 MiB。GIF 仅预览首帧。发送卡仍显示“已发送（无对方落盘确认）”。要发送普通二进制 `.png`，仍用“选择文件…”。

接收图片先显示名称、尺寸、保存或拒绝，不自动下载/解码。点“保存文件…”并选择未存在的新目标后，原文件按既有加密通道落盘，卡片显示“已保存”并异步生成缩略图；点“查看预览”打开本窗口内的受限图片。损坏、伪装扩展名或超解码尺寸时显示“文件已保存；…”原因，保留原始文件。取消、拒绝、断开与旧会话迟到结果不会恢复预览。断开清空内存预览；没有远端 URL、外部查看器或磁盘图片缓存。

预览仅用系统 ImageIO/CoreGraphics：逐段 O_NOFOLLOW 固定本地普通文件，不把原文件整体读成 Data；单张文件 ≤50 MiB，边长 ≤16384、总像素 ≤4000 万、帧数 ≤512。单串行后台解码、最多 8 个待处理请求，缩略图边长 ≤512、独立 RGBA ≤1 MiB；会话缓存最多 16 张/16 MiB（淘汰同时清除放大预览引用）。数据提供器单次读 ≤64 KiB，总读取预算 128 MiB；五秒读取软时限与取消检查不能硬中断 ImageIO 已进入的系统解码调用。尺寸/像素限制与后台队列仍生效，不承诺任意损坏内容绝对时间上限。

`check-macos-images.sh` 包含模型迟到回调/缓存淘汰、真实系统 PNG/JPEG/GIF/BMP、2048×1536 缩小、恰好 50 MiB、513 帧/零字节/超限/伪装/损坏/巨大像素/远端 URL/符号链接拒绝，以及实际 Swift→C→独立加密 TCP 往返。`check-macos-app.sh` 已纳入，`check-macos-file-sanitizers.sh` 对相同文件和图片链路运行 C++ ASan/UBSan 与 Swift ASan。

本机原生隔离测试窗口中已点击图片选择、发送、查看预览、接收保存、损坏内容保存、32 KiB/1 MiB 时取消、断开及关窗退出。合成 PNG 的发送和保存 SHA-256 均为 `70784cec87a89e1977746ba3223ed52442446a717bbca1ceb6b0844bce8b8f96`；损坏文件保留 12 字节，取消无目标/.part，断开后预览按钮消失。截图是合成回环，不是 Windows 实体会话；缩略图异步出现后偶需向下滚动，此次未改自动滚动行为。

![任务12图片消息合成回环窗口](images/task12-native-images-synthetic.png)

真实 GUI 两机：用户已报告约 0.9 KB JSON 使 Windows 接收端闪退，当前未解决；其余本轮文字/文件矩阵和图片往返仍待实机，不填成功。Windows Agent 接收本轮代码后负责运行构建/崩溃记录调查与双机验收，不要求用户在 Mac 编译或运行终端命令。
