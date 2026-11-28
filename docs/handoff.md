# 双端开发交接

## 已确认的产品安排

- 仓库为 `https://github.com/Tinkerzyx/Lan_Trans`，共同主线为 `main`。
- 当前产品版本由 `VERSION.txt` 提供，平台搭建不升版。
- 首个 Mac 目标为 Apple Silicon，先做发现、聊天、文件/文件夹和图片互传，打印后续补齐。
- 保留现有 Windows WPF 与 Win7 客户端，先完成平台基线，再逐模块迁移通信核心。
- `upstream/ipmsg-master/` 是已应用 LanTrans 修改的源码；保留它和许可证。

## 当前工作

首次将源码整理入 Git；排除构建/测试缓存、机器状态及凭据；新增统一 Windows 核心回归入口、Mac 工具链及 Swift/C++ C ABI 验证入口、双平台 CI 和环境说明。尚未开始通信引擎迁移。

Mac 工具链探针位于 `tests/toolchain/`，只是测试夹具，不能作为已实现的 Mac 客户端或通信引擎汇报。

## 验证记录

2026-11-29，在 Windows 11 上，从 Git 暂存源码导出的全新目录 `build/source-baseline-e020553c/` 完整执行 `tools/check-windows.ps1`，使用独立的 Python 3.13 环境和 `tests/requirements.txt` 对应依赖，退出码为 0。

已通过完整构建、版本十进制进位、EXE/DLL 版本一致、官方七帧图标与内嵌资源，以及 integration、lifecycle、instances、settings_policy、discovery、file-pair、image-pair 回归。包括 RSA-2048/AES-256 双向加解密与 SHA-256 签名、中文目录/空文件/空目录、离线队列重启恢复、真实双引擎双向文件/图片传输、缺失/锁定源文件与 TCP 拒绝失败反馈。日志位于本机被忽略的 `build/platform-baseline-windows.log`。

`bash -n tools/check-macos.sh` 和新增 PowerShell 入口语法检查已通过。首个源码基线 `1f73330` 已上传 GitHub，其 [首次 CI](https://github.com/Tinkerzyx/Lan_Trans/actions/runs/46165688067) 的 macOS arm64 工具链、Swift/C++ C ABI、中文与表情 UTF-8 保持、内存释放检查全部通过。Mac 实机尚未检查；现阶段尚未执行 WPF 交互、Win7 实机、安装更新或实体打印机验收。

已清空上游 `cfg.cpp` 保留的默认转发 Webhook 地址。LanTrans 的转发仍保持禁用；此变更后重新构建，并通过 `tests/settings_policy.py` 及 `tests/branding.ps1`，未改变网络协议。

首次 Windows CI 暴露旧构建脚本按名称排序时误把 `wdf` 当作 Windows SDK 版本的问题。已新增共用 `build/windows-sdk.ps1`，对完整的数字版本 SDK 按版本排序，并修正现代版、安装器、Win7 和相关测试入口。本机已通过 SDK 选择回归、PowerShell 语法检查、现代版和 Win7 原生版重建，以及 `tests/win7-bridge.ps1` 的真实引擎生命周期、UTF-8 XML、身份和错误处理回归；云端修复结果待后续提交核对。

SDK 修复后的 Windows CI 已通过构建和核心协议回归，随后在 C# 文件互传测试宿主的 XML 控制管道发现 UTF-8 BOM 问题。用隔离程序复现了 `Process.StandardInput` 在带 BOM 的 UTF-8 配置下写入 `EF BB BF` 的行为；`tests/FilePairTests.cs` 现已为父子进程显式设置无 BOM UTF-8。本机真实双引擎的双向 1/3/5 文件、混合中文目录、源文件缺失/锁定/恢复及 TCP 拒绝回归均重新通过；此修复不改变产品通信协议。

## 下一步

1. 用户在 Mac 安装完整 Xcode，并克隆仓库到本机开发目录。
2. Mac 开发会话读取本文件和 `AGENTS.md`，运行 `bash tools/check-macos.sh`，记录系统/Xcode/架构、提交号和检查结果。
3. 平台基线确认后，先提取协议合同与加密/文件夹流样本，再实现无界面共享引擎。每次只迁移一项能力，并与当前 Windows 引擎对测。

## 每次交接要更新的内容

记录工作分支/提交、完成的具体行为、真实执行的检查及结果、失败或尚未验证的范围和唯一明确的下一步。日志/临时产物放在 `build/`，结论写入本文件。切换机器前提交并推送；另一端先处理自身未提交修改再拉取。
