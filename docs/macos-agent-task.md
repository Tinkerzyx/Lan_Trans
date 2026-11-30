# Mac Agent 当前任务入口

任务12A/B/C/D已接收。当前只接 [任务12E：一次JSON定向复测](tasks/task-012e-json-gui-retest.md)，先确认两端参与者和材料就绪，按操作卡只执行一次合成JSON复测；12F完整验收尚未派发。见 [当前剩余两个收口阶段](task-012-closeout.md)。

**当前任务 12：Mac 实现与本地验证完成，交 Windows Agent 审阅验收，尚未归档。** 连续授权修正、图片消息/受限预览、实际 Swift/TCP、C11、sanitizer 与原生合成窗口见 [任务说明](tasks/task-012-macos-images-and-reliability.md) 和 handoff 文末。用户报告 Mac 发送约 0.9 KB JSON 导致 Windows 接收端闪退；实际 DLL 的合成文件兼容性回归通过，但真实 WPF 崩溃未复现/解决。12B合并修复及12C重绘恢复已接收，当前按12E做一次合成JSON定向复测，必要诊断另行安排，不得以单元测试覆盖该真实失败。

**任务 11 有条件接收：单文件图形实现、原 CI、Windows 共享/C11 与实际文件基线通过。** 原生合成窗口与 64 MiB 测试依据回执；真实 Windows/Mac GUI 文件及连续传输修正尚未验收。见 [接收与发现](tasks/task-011-macos-single-file.md)、[操作卡](macos-app.md) 和 handoff 文末，不能扩大为完整文件产品验收。执行基线为 bcda1ac/19ad7fe 加本轮最新任务文档。

**任务 10 已由 Windows 接收：原生聊天 app、桥接和打包通过。** [接收范围](tasks/task-010-macos-gui.md)，[原生应用/操作卡/截图](macos-app.md)。独立核实 `7aa7e76` 原双平台 CI success，Windows 本机共享/C11、真实现代聊天回归通过。产物 `build/macos-app/LanTrans.app` / `LanTrans-macOS.zip`，GUI 与 CLI 共用后台 C session/身份/密钥，不依赖 Terminal。原生窗口中的合成对端加密聊天已观察；真实 Windows/Mac GUI 试聊、IME 组合态和系统权限现场仍未验收，不扩大结论。

**任务 9 已由 Windows 接收通过并归档。** 实现 `5d0ebe1` / 回执 `845e877` 的原 CI 已独立核实 success，本机 MSVC/C11 和真实 Windows 现代聊天对照通过，诊断/存储/兼容接口已审阅，见 [接收依据](tasks/task-009-chat-diagnostics.md)。Mac sanitizer 依据回执，实体睡眠/换网/长期恢复仍未验收。

**任务 8 已由派发端接收通过并归档。** [回执及接收依据](tasks/task-008-real-chat.md)：用户确认双方文本正确、Windows 送达及指纹一致；最终报告已验签入站 1、正确回执 2、正常退出且无待发/超时/系统错误。证据来自 Mac 报告摘要及用户文字，原值留本机，未伪称自动 UI 观察。范围仅本次 LAN/两设备文本往返，先前失败和未归因拒绝单独保留。

**任务 7 代码/自动检查已由 Windows 接收。** 实现 `b842a87` / 回执 `b5a6aff` 的 CI 已独立核实全部通过，本机 MSVC/C11 与真实 Windows 现代聊天对照通过。见 [接收记录](tasks/task-007-chat-dev.md)。其后任务 8 已通过一次真实聊天，正式 Mac 产品仍未完成。

**任务 6 已由 Windows 接收通过并归档。** 实现 `b3d99b5` / 回执 `fa8cb33` 本机反向验收通过；EC 固定值兼容问题由派发端修正，四组完整能力参考及回归已补齐。最终运行提交 `aff2cb6` 的双平台 CI 46227820881 全部 success，含真实 Windows 现代聊天对照。见 [接收记录](tasks/task-006-ipdict-crypto.md) 和 [接口合同](ipdict-crypto.md)。这证明离线兼容及 Windows 对照，实体跨机聊天由任务 7 接续。

**任务 5 已由 Windows 派发端接收通过并归档。** 已审阅 `03e1ece`，两次用户辅助真实身份启动配对通过；[接收依据及限制](tasks/task-005-macos-identity.md) 见文末。原值留本机，报告与用户观察分别保存，未伪装 UI 自动读取。任务 5 无需重复，后续执行上方已交齐输入的任务 6。

**任务 4 已由 Windows 派发端接收验收。** 见 [真实试运行及接收结论](tasks/task-004-user-lan-test.md)。Mac 自然运行 90 秒、收到指定 Windows 目标回应并退出 0；用户文字确认 Windows 联系人出现本机账号，显示地址与 Mac en0 一致。原始报告与用户观察分别保存，没有伪装自动读取 Windows 界面；Terminal UI 仍未由工具直接观察。范围仅为双向定向发现，不扩展为全功能产品验收。

**归档状态：任务 3 已通过 Windows 接收验收。** 详见 [独立任务说明的 Windows 验收节](tasks/task-003-discovery.md)。MSVC 共享模块/C11 和上游参考核对已在 Windows 本机通过，最终运行代码的双平台 CI 已核实成功。任务 3 保留为验收归档，不重复执行。

下文任务 2 及任务 1 均为已完成记录。

## 任务 2（已验收归档）：IPDict 无加密基础编解码

**Windows 验收状态（2026-11-29）：任务 2 已通过。** 实现 `7494a95`、回传 `92d4718` 已完成 MSVC C++17 严格警告编译、八组上游参考语义/字节对照、边界检查和真正的 C11 调用验证；指定回传提交的双平台 CI 也已通过。完整证据见 `docs/handoff.md`。下一任务将在 Windows 准备签名/加密参考数据后独立派发，当前不提前安装新依赖或扩大到网络/GUI。

## 任务 1 验收与当前基线

Windows 端已验收 `3ccba58` / `ac4c73c` 回传：独立 CLT 的 C++、Swift、共享 v1 及 ASan/UBSan 检查均按记录通过，无依赖缺项。验收范围是开发工具链与测试框架，尚不是 Mac 产品或跨机互通。任务 1 已完成，下文原任务要求归档保留。

## 任务 2 输入与范围

先拉取本任务所在提交，读取 `docs/wire-protocol.md` 和 `tests/protocol/ipdict-reference.md`。Windows 已交付 `tests/protocol/ipdict-reference.txt` 的 8 个固定样本及生成源码 `tests/protocol/ExportIPDict.cpp`。它们调用生产引擎使用的上游 TLib IPDict 序列化器生成，不是手写预期 hex，也不是网络抓包、签名或加密消息样本。

本轮仅实现无加密 IPDict 编码/解析及基础字典/列表读取，新增到 `shared/engine/`；保留 v1 实现。不得修改 Windows 能力协商来规避 IPDict。不要开始网络收发、设备身份、密码学、GUI 或打印，也不升产品版本。

## 实现与验收要求

1. 按现有上游 `TLib/ipdict.h/.cpp` 核对 `IP2:<hex length>:<content>:Z`、字典/列表编码和插入顺序，完善协议文档。此格式本身没有类型标记，不能自动猜测所有值为 UTF-8 文本；字符串、整数、二进制、嵌套字典与列表由调用者的语义决定。
2. 对全部 8 个 Windows 参考样本验证解析字段和值；按生成源码的同一构造顺序重新编码，逐字节等于原样本。覆盖空字典、0/负数/有符号 64 位最大值、中文表情、空字符串、含 NUL/冒号/非 UTF-8 的二进制、插入顺序、覆盖已有键、裸嵌套字典与完整嵌套 IPDict、整数列表。不要手改固定 hex 来适配新实现。
3. Windows 参考工具已确认 `pack_size()` 包含缓冲区结尾 NUL 的空间，但 `pack()` 返回的线格式长度不包含它。按显式长度处理，既不截断值中的 NUL，也不无条件把缓冲区终止字节算入帧。
4. 严格检查长度溢出、分隔符、尾标记、越界及逐字节截断；明确多余尾字节/连续帧的消费长度行为。嵌套和条目数设置明确资源上限。重复键、非法 key 和宽松数字等边界与上游有差异时写清楚并测试；不复制上游潜在越界或整数溢出行为。
5. 新 C ABI 保持固定宽度字段、显式字节长度和清晰的借用/分配/释放约定，不暴露 Win32 类型或 C++ 对象。失败输出行为须有测试。
6. 扩展 `tools/check-portable.sh` 和独立测试，使现有 v1 与新 IPDict 测试都运行；执行正常构建、ASan/UBSan、C11 头文件检查。使用现有 CLT 即可，不新增运行时依赖或安装完整 Xcode/CMake/加密库。

完成后更新交接，记录提交号、命令/退出码、资源上限、与上游差异和未覆盖项，提交并推送后交回 Windows 端。Windows 端负责 MSVC 编译验证及上游参考对照。后续任务再独立交付签名/加密封装参考向量，不把它们算作本轮已完成。

## 任务 2 Mac 完成反馈（2026-11-28）

**本项已完成，交回 Windows 派发端验收。** 实现提交为 `7494a95`（`Add portable unencrypted IPDict codec and reference tests`），执行输入基线为 `8298976`，分支 `main`。本轮无依赖缺项、无新增安装、无未解决失败。

- 新增 `shared/engine/IPDict.h/.cpp`，提供无加密字典/列表的创建、解析、基础读取、编码与释放 C ABI，保留 v1。值保持无类型原始字节，由调用者明确解读；支持有符号 64 位整数及嵌套字典/列表。
- Windows 提供的 8 个固定样本均通过字段/值读取、相同构造顺序的重新编码和逐字节比较，未修改 `ipdict-reference.txt`。另覆盖逐字节截断、字节变异、尾字节/连续帧、非法分隔符/数字/重复键、资源上限、失败输出和所有权。
- `bash tools/check-portable.sh` 及 `LANTRANS_SANITIZER_FLAGS='-fsanitize=address,undefined -fno-omit-frame-pointer' bash tools/check-portable.sh` 均退出 0；同一入口包含 C11 严格编译和 C 调用者回环，旧 v1 样本保持通过。
- 限制为每容器 1 MiB 编码预算、1024 直接条目、256 字节 key、显式读取/构建最多深度 16。原始 bytes 不自动递归识别类型；显式读取携带深度。线上重复键拒绝，构建 upsert 保持插入位置；严格数字/非法键/尾分隔符规则与上游差异已写入 `docs/wire-protocol.md`。
- 原始日志及结果在本机忽略目录 `build/macos-task2-8298976/`；完整记录见 `docs/handoff.md` 的任务 2 验收节。未改 Windows 产品源码、能力协商、身份、打印或版本。未运行 Windows/MSVC 和完整跨机通信验收；签名/加密封装不在本项范围。

Windows 派发端负责本次 MSVC 编译与上游参考对照验收，后续工作由派发端安排；本轮不要求用户安装或操作。

## 任务 1 原始说明（已完成归档）

当前阶段准备可移植 C++ 通信核心，先验证命令行构建；根据真实缺项补充依赖。执行前读取 `AGENTS.md`、`docs/development.md`、`docs/handoff.md`，检查分支、提交和本地改动。

## 先同步现有成果

Windows 端已读取 Mac 提交 `3e1037d` 的交接、`docs/wire-protocol.md` 和初始 v1 解析器。实机已有 CLT、Clang 21 和 Swift 6.4.2，独立 Swift/C++ 探针已通过；现阶段沿用这些工具，无需安装完整 Xcode。请保留本地改动并拉取合并后的工具链调整，记录实际分支与提交。

远程有更新时先合并或变基并保留两边内容，不强制推送，不覆盖另一端的交接记录。

## 最小依赖

本轮必需：Apple Silicon 原生 arm64、Git、Apple Clang/链接器和 macOS SDK。先检查已有工具是否能编译运行，再安装缺项。可使用独立 Command Line Tools，不把完整 Xcode 当作前提。

```bash
uname -m
xcode-select --print-path
xcrun --sdk macosx --show-sdk-path
xcrun clang++ --version
bash tools/check-macos.sh
bash tools/check-macos.sh --swift
bash tools/check-portable.sh
```

若工具或 SDK 缺失，使用 `xcode-select --install` 请求安装与当前系统兼容的 Command Line Tools；需要系统交互的安装由用户在 Mac 上完成。安装后重跑检查。不要静默更换已有的全局开发目录。

只有在验证 Swift 界面桥接时，才运行 `bash tools/check-macos.sh --swift`。先检查 `xcrun swiftc --version`；缺失时记录具体缺项并配置兼容工具链，不直接把安装完整 Xcode 作为唯一修复。完整 Xcode 在采用依赖 `xcodebuild` 的应用工程或需要其调试工具时再配置。

当前探针不需要 Homebrew、CMake、Python、Node/Electron、额外加密库或付费开发者账户。后续共享工程实际引入 CMake、协议测试或加密实现时，再按该工程声明的版本补齐；本轮不提前安装。

## 协议接续安排

保留现有严格 v1 子集及合成样本的定位。下一步先提取 IPDict 序列化、签名覆盖字节及加密封装的固定向量，并补充加密附件和目录流的分片/截断行为样本。Windows 端负责提供现有引擎生成的参考字节并验证兼容性，Mac 端负责共享实现和 CLT/sanitizer 验证。未完成 IPDict 前不要宣告兼容默认现代 Windows 通信，也不要为绕过它而修改 Windows 能力协商。需要密码学依赖时先列明算法、所需接口与兼容依据，再选定最小库和版本。

## 反馈与验收

将命令、退出码和原始日志保存到被忽略的 `build/`；在交接文档记录系统、架构、工具版本、SDK 路径、C++ 检查结果、Swift 是否执行及结果、实际安装的依赖和未解决事项。未运行的检查明确标记未运行。

协议框架文档要给出实际仓库路径及对应源码/测试依据；协议草案和已实测互通能力分开标注。完成提交、推送，并报告分支和提交号。当前不改 Windows 协议，不开启打印或其他禁用功能，不升级产品版本。

## Mac Agent 完成反馈（2026-11-28）

**派发任务状态：已完成，交回 Windows 派发端验收。** 实机执行基线为 `main` / `6fb9440`，详细验收结果已提交并推送为 `3ccba58`（`Record successful standalone CLT checks on Mac`）。

- 已同步源码并读取规定文档，未丢弃双方改动。
- 原生 arm64、Git、Apple Clang/链接器和 macOS SDK 均已具备。本轮缺少依赖：无；新增安装：无；未解决的本轮失败：无。
- 最小 C++、可选 Swift/C++ 桥接、共享 v1 帧测试、AddressSanitizer/UndefinedBehaviorSanitizer 检查全部通过。命令、退出码、系统/SDK/工具版本、日志位置和未运行范围见 `docs/handoff.md` 的“Mac 独立 CLT 新版入口验收”节。
- 未更换全局开发目录，未修改 Windows 协议/能力协商、生产身份、打印或产品版本。协议说明仍明确区分草案、合成样本与真实互通。

反馈给派发端：当前 Mac 环境可承担已派发的命令行 C++/Swift 与 sanitizer 验证，无需要求用户安装完整 Xcode。本项已完成；后续任务的安排和派发由 Windows 端负责。此前约定由 Windows 端提供的 IPDict/加密附件/目录流真实引擎参考字节尚未在本次派发中交付，它们不属于本轮工具链验收缺项，也未被宣告为已经实现或验证。
