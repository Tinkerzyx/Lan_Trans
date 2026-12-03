# macOS IPMessenger独立构建说明

本入口只构建上游0.14.3实验应用，不是LanTrans发布构建。前置为完整Xcode及其首次初始化完成，Apple Silicon Mac和可访问的Sparkle依赖源。

运行bash tools/build-ipmessenger-baseline.sh。脚本将92个原始文件复制到build/task13b/source，使用Debug和arm64，并以命令参数将实验最低系统设为12.0（原工程11.5不被Xcode27.2支持），构建输出位于build/task13b/DerivedData；不更改上游源码或全局工具链设置。本地构建关闭开发者证书签名，不代表对外分发已完成Developer ID签名/公证。

依赖锁文件随本任务保存于ipmessenger-macos-Package.resolved，构建时复制至隔离工程，禁止自动选取其他版本。实际版本、revision和结果见13B回执。

Acknowledgement.pdf的文本提取副本见ipmessenger-macos-Acknowledgement.txt；原PDF保留在上游resource目录。文内列出Sparkle（MIT）、bsdiff/bspatch（BSD风格两条款）、sais-lite（MIT）、Ed25519（zlib风格三项限制）和SUSignatureVerifier（BSD风格两条款）。再分发时需保留各自版权及通知；该旧致谢不能代替本次解析版本的完整LICENSE文件。

首次启动前检查2425监听。已运行的LanTrans不应被强退；上游原版需单独端口/配置并明确标识。13B只验证构建和启动，不承诺目录/图片/现代加密附件与LanTrans兼容；这些由13C验证。


本次锁定Sparkle2.10.1，revision ab7d71291238df6e0492143b120c9b696a35f603；完整许可见ipmessenger-macos-Sparkle-2.10.1-LICENSE.txt。若SwiftPM原生下载长时间无进展，可从该版本Package.swift所列官方URL下载Sparkle-for-Swift-Package-Manager.zip，以LANTRANS_SPARKLE_ARCHIVE=/absolute/path/to/archive.zip bash tools/build-ipmessenger-baseline.sh提供缓存。脚本要求SHA256恰为4c2e48a3e50ebcc2c88a58a4c7264a1a99c3c31857ce754357afb9cdb323022a，然后放入SwiftPM正常缓存；仍由SwiftPM完成解包/校验，不改Package.swift或远端地址。缓存键依据[SwiftPM源码](https://github.com/swiftlang/swift-package-manager/blob/main/Sources/Workspace/Workspace%2BBinaryArtifacts.swift)；未来工具链若改变格式，应重新核对。

Sparkle2.10.1的Package.swift自身也要求macOS12；后续产品最低版本须同时考虑依赖约束，不能仅依据本次SDK错误。
