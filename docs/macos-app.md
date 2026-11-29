# LanTrans 原生 Mac 聊天应用

任务 10 交付 SwiftUI `LanTrans.app`，原生窗口直接连接已有会话内核。当前是 Apple Silicon 的本地聊天开发交付：一个手动 IPv4 对端、加密文本、首次信任、消息状态和断开。文件/目录/图片后续接入同一窗口，本轮没有不可工作的附件按钮，不是完整正式版。

## 产物和使用卡

```bash
bash tools/build-macos-app.sh
```

普通产物为 `build/macos-app/LanTrans.app` 和 `build/macos-app/LanTrans-macOS.zip`。构建需要已有 CLT/Swift/SDK；**使用构建后的 app 不需要 Terminal、Python、Node 或编译工具**，可以复制到含中文/空格的目录后打开。zip 用系统 ditto 保留可执行权限，CI 同样上传普通 zip artifact；不把 build/ 应用或用户材料提交 Git。

派发端审阅后安排窗口试聊：

1. 双击 `LanTrans.app`，在左侧填写 Windows Wi-Fi/以太网 IPv4，点击连接。先退出旧 CLI 探针以释放 2425；应用不关闭无关程序、不共享端口掩盖占用。
2. 首次连接，在原生确认框核对 Windows `tools/Start-Windows-Chat-Test.cmd` 显示的完整 64 字符公钥指纹；可复制指纹，比对一致后点击接受。拒绝或断开不建立聊天，同 ID 换钥会阻断。已有相同 pin 不重复确认。系统若出现本地网络权限提示，由用户正常选择，不由 Agent 代授。
3. 右侧编辑框支持中文、表情、多行和粘贴，回车只换行，**明确点击发送**。未就绪或空白/超限输入不可发送；草稿保留。消息显示待发、送达、超时，传输回执不标为已读。
4. Windows 看到的 GUI 名称是 **LanTrans Mac**，旧 CLI 仍为 **LanTrans Mac CHAT DEV**；身份 token/密钥相同，显示名不是设备主键。窗口只保留本次内存会话，最多 500 条且文本总量最多 8 MiB，无新增磁盘聊天历史。
5. 左侧断开后可重连；关闭最后窗口或 Cmd+Q 会异步断开并退出，最小化不主动断开。GUI 无 CLI 的十分钟测试截止。端点改变需重新选择，同 ID 换钥不自动替换，详情见既有信任/恢复合同。
6. 诊断详情显示当前脱敏计数；断开后保存完整 schema 2 报告，可导出到用户选择的位置。报告不写身份、公钥、指纹、IP 或正文。

此处是使用卡，不代表已经做过实体 Windows/Mac GUI 聊天。任务 8 已接收的是此前 CLI 的一次真实往返；本次 GUI 真机试聊留派发端组织。

## 架构与 ABI

- `macos/SessionTransport.swift` 在私有串行 DispatchQueue 调用窄 C ABI，复制事件数据后回主线程；`ChatModel.swift` 在 MainActor 更新联系人、草稿、消息和状态，SwiftUI 视图只处理界面。没有 CLI 子进程或 stdout 解析。
- `platform/macos/MacSessionEngine.cpp` 是从原 ChatDev.cpp 提取的终端无关存储/UDP/协商/信任/Chat/诊断逻辑。薄 `ChatDev.cpp` 仅处理 stdin/stdout、命令和测试时限，保留任务 7–9 的入口与回归。两端使用同一份网络/密码学/会话实现。
- 每个 opaque `LT_MSession` 有一个后台串行 worker 独占 socket、Store、key、Chat。调用方入参立即复制，命令最多 64/1 MiB，事件最多 128/4 MiB，满时明确结束，不无限累计。实际收发仍是原固定目标、验签后投递及有限重试/去重，没有协议降级。
- C 头 `MacSession.h` 只含固定宽度字段、显式字节长度和不透明 handle：Create、Connect、Trust、Send、Disconnect、Status、Peek、Consume、Free。无 Apple/C++ 对象，没有私钥/身份/存储覆盖参数。name 仅为显示资料，report_path 仅为诊断位置。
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
