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

`bash -n tools/check-macos.sh` 和新增 PowerShell 入口语法检查已通过。Mac 实机尚未检查；云端 CI 结果待首次推送后核对。现阶段尚未执行 WPF 交互、Win7 实机、安装更新或实体打印机验收。

已清空上游 `cfg.cpp` 保留的默认转发 Webhook 地址。LanTrans 的转发仍保持禁用；此变更后重新构建，并通过 `tests/settings_policy.py` 及 `tests/branding.ps1`，未改变网络协议。

## 下一步

1. 用户在 Mac 安装完整 Xcode，并克隆仓库到本机开发目录。
2. Mac 开发会话读取本文件和 `AGENTS.md`，运行 `bash tools/check-macos.sh`，记录系统/Xcode/架构、提交号和检查结果。
3. 平台基线确认后，先提取协议合同与加密/文件夹流样本，再实现无界面共享引擎。每次只迁移一项能力，并与当前 Windows 引擎对测。

## 每次交接要更新的内容

记录工作分支/提交、完成的具体行为、真实执行的检查及结果、失败或尚未验证的范围和唯一明确的下一步。日志/临时产物放在 `build/`，结论写入本文件。切换机器前提交并推送；另一端先处理自身未提交修改再拉取。
