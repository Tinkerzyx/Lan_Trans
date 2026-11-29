# 任务 10：可双击使用的 Mac 原生聊天界面

状态：**Mac 原生 app 已交付，本机检查与双平台 CI 全部通过；待 Windows 派发端接收。** 用户明确要求尽快有界面并完善功能，本轮直接交付真实 `.app` 聊天窗口。先同步本提交，读取 AGENTS.md、development.md、handoff.md、mac-chat-dev.md、chat-diagnostics.md 和 product-roadmap.md。任务 9 已完成派发端接收；现有共享协议/密码学/信任/会话可复用，无需等待文件协议或用户再跑终端测试。

派发基线 `b11e68b` 的 [双平台 CI 46264945488](https://github.com/Tinkerzyx/Lan_Trans/actions/runs/46264945488) 已全部 success，含原产品/内核/诊断恢复与新增 Windows 真实附件元数据参考。GUI 本身是此任务待实现的交付，不把基线成功写成已有界面验收。

## 可验收交付

Mac Agent 构建 `build/macos-app/LanTrans.app`，用户能在 Finder 双击打开原生窗口，输入 Windows IP、看到设备和连接状态、在界面确认首次公钥、收发真实加密文本、看到待发/送达/失败并正常断开/退出。日常使用无需打开 Terminal、输入编译命令或安装 Python/Node。交付源代码、构建脚本、可运行 app/打包产物的位置、截图/实际观察和操作卡，不以界面草图或模拟消息代替真实会话。

首轮仍是一个手动指定 IPv4 对端，后续自动发现/多联系人在此架构扩展；不伪造联系人。文件/目录/图片的真实处理随后接进同一界面，本轮不显示不可工作的发送文件/图片按钮，不把聊天版称为功能齐全的正式版。

## 分层与桥接

1. SwiftUI 视图/模型放 `macos/`，平台适配放 `platform/macos/`，协议继续在 `shared/engine/`。从 ChatDev.cpp 提取终端无关的会话适配（存储、UDP、协商、信任、共享 Chat、诊断），CLI 与 GUI 共用同一份逻辑；stdin/stdout、命令解析留在薄适配中。保留所有既有 CLI/C11/回归。禁止 GUI 启动 CLI 子进程并解析 stdout，也不另外复制网络/加密实现。
2. 为 Swift 提供窄 C ABI：不透明 session、连接/断开/明确接受或拒绝信任、发送 UTF-8、状态/事件读取与释放。保留显式字节长度、固定宽度、同库释放；跨异步边界的数据立即复制。不能让 Swift 持有已失效的临时 C 指针或把 Apple/C++ 对象放公共头。
3. 单一后台串行执行上下文拥有 socket、key、Store 和 Chat 状态，UI 更新回主线程；网络、密钥生成、磁盘和等待不阻塞主线程。断开/释放有界且可重复，旧会话事件/确认不能落到新连接（session/generation 对应），关窗释放 2425。正在连接时取消、重复连接、旧信任框延迟确认均须测试。
4. 沿用真实 MacIdentity 和严格 LanTransDev 密钥/pin 存储，GUI/CLI 保持同一身份/密钥；禁止清存储、新建默认测试身份或自动换钥来让 GUI 看似连通。首次接受是用户操作，拒绝不发送消息；换钥阻断。确认框关联本次对端和会话，关闭/断开使旧确认失效。
5. GUI 日志使用独立用户 Logs/Caches 子目录；**不要先创建 Application Support/LanTransDev 密钥根来放报告**，现有 Store 的首次初始化用“根是否新建”区分合法初次生成/私钥丢失。GUI 不依赖仓库当前目录，日志/密钥不放只读 app bundle；诊断仍按 schema 2 去身份/正文，windows_ui 保持实际证据含义。

## 界面要求

- 主窗口标题严格为 `LanTrans Ver. <VERSION.txt>`，版本从构建时 bundle 元数据读取，不手写第二版本源。本轮为本地开发交付，不发布或擅自升版。
- 使用 SwiftUI，必要处少量 AppKit；先利用当前 CLT/Swift/系统 SDK 和已有 C ABI 探针，不预先安装完整 Xcode、Electron、第三方 UI/包管理器。核实实际 API availability，保持当前 12.0 构建目标或明确记录确有必要的变化，不能把 CI 系统号当最低支持系统号。
- 简洁双栏：左侧当前真实设备/手动 IP 添加与连接，右侧真实会话、不同方向文本及时间/送达状态。初始空状态告诉用户填写 Windows 的 Wi-Fi/以太网 IP。使用系统字体/颜色，明暗模式与缩放可读，窗口可调整（参考最小 840×560），错误在界面可见并给可执行提示。
- 输入支持中文输入法、表情、多行、粘贴，空白不发送，超过 16 KiB 清楚提示且可继续修改；以明确发送按钮为首轮可靠入口，回车可换行。若加快捷发送，必须处理输入法组合态，不能把选字回车发出去。未就绪时发送不可用，但输入草稿可保留。
- 首次信任用原生对话框，显示对端/64 字符指纹、复制、接受/拒绝；说明对照 Windows 指纹入口。没有默认自动接受。已有 pin 的同钥连接不用重复确认。
- 显示寻找设备/等待确认/已连接/断开/失败，以及消息待发/送达/超时；前台不铺协议码、包号或后台计数。用户可打开简洁诊断详情/导出脱敏报告。失败不删除输入，不假显示送达，v1 传输回执不标成已读。
- 联系人名称和身份主键分开；改显示名不产生新设备。GUI 可显示友好 Mac 名，原 CHAT DEV 名称保留给 CLI 测试；操作卡记录 Windows 将看到的名称。
- 会话展示内存有界（例如最多 500 条且总文本最多 8 MiB）；首轮无需新增磁盘聊天历史方案，清楚记录当前只保留本次窗口会话。后台不自动写正文到诊断。
- 使用用户官方 `assets/LanTrans.ico` 作为图标来源，保留原七帧不改。Mac 所需 icns/png 可用系统工具/SDK派生到 build/，不重绘或换回旧图标；App/Finder/Dock 品牌来源一致。

## 应用生命周期与构建

提供 `tools/build-macos-app.sh`，从现有源和 VERSION.txt 生成 bundle/Info.plist/版本/图标及必要本地签名。正式用户入口是原生 app，不能靠 Terminal 保持后台通信。首轮关闭最后窗口/Cmd+Q 应断开并退出，最小化可继续会话；GUI 不因 CLI 的 10 分钟测试时限自行关闭。重开 app 不要求删除钥匙或手工处理旧进程。

bundle 使用稳定开发标识及准确的本地网络用途说明；新的图形进程若触发系统本地网络权限，由用户正常选择，不能代授、关防火墙或改系统权限绕过。app 可复制到含空格/中文路径后使用，不能运行时回找 repo/VERSION.txt、依赖 Python/工具链或任意 build 输出。仅打包运行必需资源/库/许可证，不带测试密钥、用户存储、日志或编译缓存。

CI 构建 `.app` 并生成保留权限的 zip artifact（例如用系统 ditto），供审阅下载/本机保存；不发布 release、不做安装更新、公证或付费签名账户配置。普通临时构建/本地签名不是正式分发验收，不宣称 Gatekeeper/全部系统兼容通过。

普通可运行产物与 sanitizer 检查用不同输出目录，zip 前核对正常构建/链接路径。包中不能残留对本机工具链/sanitizer runtime/build 目录的依赖；复制 app 后的测试需验证这一点，不能只在编译机器原目录启动就认定可交付。

## 检查和回传

1. 新 common session/Swift bridge 的真正 C11、所有权/生命周期、后台事件、连接取消/重复连接/过期确认/关窗释放，以及 ViewModel 的阶段和消息状态更新，使用自有回环和隔离测试存储。生产 app 无身份/私钥/存储覆盖入口，mock 仅独立测试目标。
2. 通过实际桥接入口完成协商、明确确认、双向中文/表情/LF、重试/去重/超时/断开再连接，原全部回归和适用 sanitizer 保持通过。不能只测旧 CLI 而声称 GUI 接入通过；也不能让真实 GUI 用模拟消息代替通讯。
3. 在当前工具允许时实际打开原生 app、观察窗口/中文输入/发送/信任/错误/调整大小/退出，保存使用合成测试对端的截图和日志。遵守工具/技能权限；受限就如实记录未观察项，不能绕过 Terminal 或其他 UI 拒绝，也不把 headless/model 测试写成实际点击通过。
4. 新增 Mac CI 构建/桥接/模型与会话检查、zip artifact，Windows 共享/C11/原生聊天/文件参考回归保持成功。来源清楚的小型合成测试产物可用于回传，真实对端信息/正文留本机。
5. 提交后回报源码/CI、`.app` 和 zip 路径、实际窗口观察/截图、命令退出码、依赖增量、未完成项。没有实际跨机 GUI 聊天时不预填；派发端接收后组织用户直接用窗口试聊。

Windows 端已同期准备 `tests/protocol/file-offer-reference.*` 六组真实附件元数据参考，不阻塞本任务。界面交付后下一项直接把单文件/图片互传接入此 app；不要另造新终端入口或把更多诊断微调当作主要交付。

## Mac 实现回传（2026-11-29，America/Los_Angeles）

已交真实 `build/macos-app/LanTrans.app` / `LanTrans-macOS.zip`，原生 SwiftUI 双栏聊天与同一后台 session/身份/密钥/信任、窄 C ABI/代号隔离、内存限额、报告和生命周期均已接入。操作卡和 ABI/打包/未测边界见 `docs/macos-app.md`，实际命令/退出码/窗口观察/截图见 handoff 任务 10 节。旧全套、真正 C11、新 Swift 实际桥接/模型/生命周期/包检查及适用 sanitizer 均通过；源码 `7aa7e76` 的双平台 CI 已全部通过。合成原生聊天截图已随仓库保存，不把它当真实 Windows GUI 验收。

最终回执：实现 `7aa7e7693e53a3d86072f246c2ae7a6a27a1f263`，[CI 46274536470 全部 success](https://github.com/Tinkerzyx/Lan_Trans/actions/runs/46274536470)，[Mac 应用 artifact](https://github.com/Tinkerzyx/Lan_Trans/actions/runs/46274536470/artifacts/15315199709)（七天保留）。精确步骤结果已核对，完整命令/窗口证据/未测范围在 handoff 任务 10 最终云端回执。实体 GUI 双机试聊待派发端接收组织，未预填完成。

## Windows 接收结论

已拉取实现 `7aa7e76` / 回执 `e362477`，审阅原生 SwiftUI/会话 C ABI、后台所有权/generation、信任/草稿/消息状态、打包和原生合成截图；未发现阻塞本轮交付的问题。独立读取 GitHub 核实上述原 CI 的精确 head SHA、两项 job 均 success；本机 `tools/check-portable.ps1` 与 `tests/ipdict_chat_pair.py` 退出 0。Mac 原 sanitizer/原生窗口操作依据可追溯回执，未声称在 Windows 执行 Mac UI。

接收范围为原生图形聊天开发版和自动/合成对端证据。真实两机 GUI、真实输入法组合态、Finder 双击和系统权限现场继续待测；不是文件功能或正式分发验收。下一任务 11 已独立派发，同一窗口内接入双向加密单文件；Windows 实际传输输入及本机兼容修复已交齐，见 docs/file-transfer.md。
