# Mac Agent 当前任务：最小构建依赖与交接同步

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
